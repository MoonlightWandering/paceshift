"""Orchestrator Agent — state machine, event routing, struggle detection."""

from __future__ import annotations

import logging
from datetime import datetime, timedelta

from fastapi import APIRouter, HTTPException

from app.firebase import get_firestore_db
from app.models.requests import (
    EventType,
    OrchestratorEventRequest,
    ReplanRequest,
    StateResponse,
)
from app.models.schemas import ModuleStruggleData, UserState, UserStateDoc

router = APIRouter(prefix="/api/orchestrator", tags=["orchestrator"])
logger = logging.getLogger(__name__)

# ── Thresholds ──────────────────────────────────────────────
SLIPPING_MISSES = 1
DISENGAGED_MISSES = 3
DISENGAGED_HOURS = 48
ON_TRACK_PCT = 0.80

# Struggle detection thresholds
STRUGGLE_SKIP_THRESHOLD = 2       # 2+ skips on same module → struggling
STRUGGLE_SCORE_THRESHOLD = 0.50   # quiz avg < 50% → struggling


def _now() -> datetime:
    return datetime.utcnow()


# ── XP Helper ───────────────────────────────────────────────

def _add_xp(db, uid: str, amount: int, reason: str):
    """Atomically add XP to user's total and weekly count."""
    xp_ref = db.collection("users").document(uid).collection("xp").document("current")
    xp_doc = xp_ref.get()

    if xp_doc.exists:
        data = xp_doc.to_dict()
        data["total"] = data.get("total", 0) + amount
        data["this_week"] = data.get("this_week", 0) + amount
    else:
        data = {"total": amount, "this_week": amount, "last_reset": _now().isoformat()}

    xp_ref.set(data, merge=True)

    # Log the XP event
    db.collection("users").document(uid).collection("xp_history").add(
        {"amount": amount, "reason": reason, "timestamp": _now().isoformat()}
    )


# ── State Transition Logic ──────────────────────────────────

def _evaluate_transition(
    current: UserState,
    event: EventType,
    state_doc: UserStateDoc,
) -> UserState:
    """Pure function: given current state + event → new state."""

    if event == EventType.APP_OPENED and current == UserState.DISENGAGED:
        return UserState.RETURNING

    if event in (EventType.TASK_COMPLETED, EventType.SESSION_ENDED):
        if current in (UserState.RETURNING, UserState.SLIPPING):
            return UserState.ON_TRACK
        return UserState.ON_TRACK

    if event == EventType.TASK_SKIPPED:
        misses = state_doc.consecutive_misses + 1
        if misses >= DISENGAGED_MISSES:
            return UserState.DISENGAGED
        if misses >= SLIPPING_MISSES:
            return UserState.SLIPPING

    return current


async def _check_inactivity(uid: str, state_doc: UserStateDoc) -> UserState | None:
    """Promote to DISENGAGED if no app open in 48 h."""
    if state_doc.current_state == UserState.DISENGAGED:
        return None
    if state_doc.last_app_open:
        delta = _now() - state_doc.last_app_open
        if delta > timedelta(hours=DISENGAGED_HOURS):
            return UserState.DISENGAGED
    return None


# ── Struggle Detection ──────────────────────────────────────

async def _track_module_performance(
    db, uid: str, course_id: str, module_id: str, module_title: str,
    *, skip: bool = False, quiz_score: float | None = None,
) -> ModuleStruggleData:
    """Record a skip or quiz score for a module and return updated struggle data."""
    struggle_ref = (
        db.collection("users").document(uid)
        .collection("courses").document(course_id)
        .collection("module_struggles").document(module_id)
    )
    doc = struggle_ref.get()
    if doc.exists:
        data = ModuleStruggleData(**doc.to_dict())
    else:
        data = ModuleStruggleData(module_id=module_id, module_title=module_title)

    if skip:
        data.skip_count += 1

    if quiz_score is not None:
        data.quiz_scores.append(quiz_score)
        data.avg_quiz_score = sum(data.quiz_scores) / len(data.quiz_scores)

    # Evaluate struggle
    was_struggling = data.is_struggling
    data.is_struggling = (
        data.skip_count >= STRUGGLE_SKIP_THRESHOLD
        or (data.avg_quiz_score is not None and data.avg_quiz_score < STRUGGLE_SCORE_THRESHOLD)
    )

    struggle_ref.set(data.model_dump(), merge=True)
    return data


async def _handle_struggle(db, uid: str, course_id: str, struggle: ModuleStruggleData):
    """When struggle is detected, auto-trigger micro-lessons + timeline extension."""
    actions_taken = []

    # 1. Auto-generate micro-lessons if not already done
    if not struggle.micro_lessons_generated:
        try:
            from app.agents.content import _generate_micro_lessons_internal
            lessons = await _generate_micro_lessons_internal(
                uid, course_id, struggle.module_id
            )
            actions_taken.append(f"generated_{len(lessons)}_micro_lessons")

            # Mark as generated
            struggle_ref = (
                db.collection("users").document(uid)
                .collection("courses").document(course_id)
                .collection("module_struggles").document(struggle.module_id)
            )
            struggle_ref.set({"micro_lessons_generated": True}, merge=True)
        except Exception as e:
            logger.error(f"Failed to generate micro-lessons for {uid}/{struggle.module_id}: {e}")

    # 2. Extend timeline for this specific module
    if not struggle.timeline_extended:
        try:
            from app.agents.schedule import _extend_module_timeline
            await _extend_module_timeline(uid, course_id, struggle.module_id)
            actions_taken.append("extended_timeline")

            struggle_ref = (
                db.collection("users").document(uid)
                .collection("courses").document(course_id)
                .collection("module_struggles").document(struggle.module_id)
            )
            struggle_ref.set({"timeline_extended": True}, merge=True)
        except Exception as e:
            logger.error(f"Failed to extend timeline for {uid}/{struggle.module_id}: {e}")

    # 3. Generate supplementary material
    if struggle.avg_quiz_score is not None and struggle.avg_quiz_score < STRUGGLE_SCORE_THRESHOLD:
        try:
            from app.agents.content import _generate_supplement_internal
            await _generate_supplement_internal(uid, course_id, struggle.module_id, struggle.module_title)
            actions_taken.append("generated_supplement")
        except Exception as e:
            logger.error(f"Failed to generate supplement for {uid}/{struggle.module_id}: {e}")

    # Log intervention
    if actions_taken:
        db.collection("users").document(uid).collection("intervention_logs").add(
            {
                "timestamp": _now().isoformat(),
                "from_state": "struggling",
                "to_state": "struggling_assisted",
                "action_taken": ",".join(actions_taken),
                "agent": "orchestrator",
                "module_id": struggle.module_id,
                "skip_count": struggle.skip_count,
                "avg_quiz_score": struggle.avg_quiz_score,
            }
        )

    return actions_taken


def _extract_module_info(db, uid: str, course_id: str, task_id: str | None) -> tuple[str | None, str]:
    """Look up module_id and module_title from a task_id in the active plan."""
    if not task_id or not course_id:
        return None, ""

    plan_doc = (
        db.collection("users").document(uid)
        .collection("courses").document(course_id)
        .collection("active_plan").document("current")
        .get()
    )
    if not plan_doc.exists:
        return None, ""

    tasks = plan_doc.to_dict().get("tasks", [])
    for t in tasks:
        if t.get("id") == task_id:
            return t.get("module_id"), t.get("module_title", "")
    return None, ""


# ── Achievement & Module Helpers ────────────────────────────

def _award_achievement(db, uid: str, achievement_id: str, name: str):
    """Award an achievement if not already earned (idempotent)."""
    ach_ref = db.collection("users").document(uid).collection("achievements")
    existing = ach_ref.where("id", "==", achievement_id).get()
    if not existing:
        ach_ref.add({
            "id": achievement_id,
            "name": name,
            "earned_at": _now().isoformat(),
        })


def _check_module_completion(db, uid: str, course_id: str, task_id: str | None):
    """Check if all tasks in a module are complete → award XP + check course completion."""
    if not task_id:
        return

    plan_ref = (
        db.collection("users").document(uid)
        .collection("courses").document(course_id)
        .collection("active_plan").document("current")
    )
    plan_doc = plan_ref.get()
    if not plan_doc.exists:
        return

    plan = plan_doc.to_dict()
    tasks = plan.get("tasks", [])

    # Find the module this task belongs to
    target_module = None
    for t in tasks:
        if t.get("id") == task_id:
            target_module = t.get("module_id")
            break

    if not target_module:
        return

    # Check if all tasks in the module are completed
    module_tasks = [t for t in tasks if t.get("module_id") == target_module]
    all_done = all(t.get("status") == "completed" for t in module_tasks)

    if all_done and module_tasks:
        _add_xp(db, uid, 50, f"module_completed:{target_module}")

        # Check if ALL modules are done → "Syllabus Slayer"
        all_tasks_done = all(t.get("status") == "completed" for t in tasks)
        if all_tasks_done:
            _award_achievement(db, uid, "syllabus_slayer", "Syllabus Slayer")
            _add_xp(db, uid, 200, "course_completed")


# ── Endpoints ───────────────────────────────────────────────

@router.post("/event")
async def receive_event(req: OrchestratorEventRequest):
    db = get_firestore_db()
    state_ref = db.collection("users").document(req.uid).collection("state").document("current")

    doc = state_ref.get()
    if doc.exists:
        state_doc = UserStateDoc(**doc.to_dict())
    else:
        state_doc = UserStateDoc()

    old_state = state_doc.current_state

    # Update consecutive misses
    if req.event_type == EventType.TASK_SKIPPED:
        state_doc.consecutive_misses += 1
    elif req.event_type in (EventType.TASK_COMPLETED, EventType.SESSION_ENDED):
        state_doc.consecutive_misses = 0

    if req.event_type == EventType.APP_OPENED:
        state_doc.last_app_open = _now()

    # Also check for inactivity-based transitions
    inactivity_state = await _check_inactivity(req.uid, state_doc)
    if inactivity_state:
        state_doc.current_state = inactivity_state

    new_state = _evaluate_transition(old_state, req.event_type, state_doc)

    state_doc.current_state = new_state
    state_doc.last_transition = _now()

    state_ref.set(state_doc.model_dump(), merge=True)

    # ── Update task status in active plan ──
    if req.course_id and req.task_id and req.event_type in (EventType.TASK_COMPLETED, EventType.TASK_SKIPPED):
        new_status = "completed" if req.event_type == EventType.TASK_COMPLETED else "skipped"
        plan_ref = (
            db.collection("users").document(req.uid)
            .collection("courses").document(req.course_id)
            .collection("active_plan").document("current")
        )
        plan_doc = plan_ref.get()
        if plan_doc.exists:
            plan = plan_doc.to_dict()
            tasks = plan.get("tasks", [])
            for t in tasks:
                if t.get("id") == req.task_id:
                    t["status"] = new_status
                    if new_status == "completed":
                        t["completed_at"] = _now().isoformat()
                    break
            plan_ref.set({"tasks": tasks}, merge=True)

    # ── Struggle detection for skips and quiz completions ──
    struggle_actions = []
    if req.course_id and req.event_type in (EventType.TASK_SKIPPED, EventType.QUIZ_COMPLETED):
        module_id, module_title = _extract_module_info(db, req.uid, req.course_id, req.task_id)

        # For quiz events, module_id can also come from metadata
        if not module_id and req.metadata.get("module_id"):
            module_id = req.metadata["module_id"]
            module_title = req.metadata.get("module_title", "")

        if module_id:
            quiz_score = req.metadata.get("score") if req.event_type == EventType.QUIZ_COMPLETED else None
            is_skip = req.event_type == EventType.TASK_SKIPPED

            struggle_data = await _track_module_performance(
                db, req.uid, req.course_id, module_id, module_title,
                skip=is_skip, quiz_score=quiz_score,
            )

            if struggle_data.is_struggling:
                struggle_actions = await _handle_struggle(
                    db, req.uid, req.course_id, struggle_data
                )

    # Log transition if state changed
    if old_state != new_state:
        db.collection("users").document(req.uid).collection("intervention_logs").add(
            {
                "timestamp": _now().isoformat(),
                "from_state": old_state.value,
                "to_state": new_state.value,
                "action_taken": f"event:{req.event_type.value}",
                "agent": "orchestrator",
            }
        )

        # Trigger replanning for state changes that need it
        if new_state in (UserState.SLIPPING, UserState.DISENGAGED, UserState.RETURNING):
            if req.course_id:
                from app.agents.schedule import _apply_replan

                await _apply_replan(
                    ReplanRequest(uid=req.uid, course_id=req.course_id, trigger=new_state)
                )

    # Update XP for task completion
    achievements_earned = []
    if req.event_type == EventType.TASK_COMPLETED:
        _add_xp(db, req.uid, 10, "task_completed")

        # ── Streak tracking ──
        streak_ref = db.collection("users").document(req.uid).collection("streak").document("current")
        streak_doc = streak_ref.get()
        streak = streak_doc.to_dict() if streak_doc.exists else {"current": 0, "longest": 0, "freeze_count": 0, "last_active_date": None}
        today = _now().date().isoformat()

        if streak.get("last_active_date") != today:
            last_active = streak.get("last_active_date")
            yesterday = (_now().date() - timedelta(days=1)).isoformat()

            if last_active == yesterday:
                # Consecutive day
                streak["current"] = streak.get("current", 0) + 1
            elif last_active and last_active < yesterday:
                # Missed day(s) — check streak freeze
                if streak.get("freeze_count", 0) > 0:
                    streak["freeze_count"] -= 1
                    streak["current"] = streak.get("current", 0) + 1
                else:
                    streak["current"] = 1  # Reset
            else:
                streak["current"] = max(streak.get("current", 0), 1)

            streak["last_active_date"] = today
            if streak["current"] > streak.get("longest", 0):
                streak["longest"] = streak["current"]

            # Earn streak freeze every 7 days (max 3)
            if streak["current"] > 0 and streak["current"] % 7 == 0:
                streak["freeze_count"] = min(streak.get("freeze_count", 0) + 1, 3)
                _add_xp(db, req.uid, 100, "7_day_streak_bonus")

            streak_ref.set(streak, merge=True)

            # ── Check streak milestones ──
            milestones = [3, 7, 14, 30, 50, 100]
            milestone_names = {3: "3-Day Streak", 7: "Week Warrior", 14: "Two Week Titan",
                               30: "Monthly Master", 50: "Fifty Fire", 100: "Century Legend"}
            for m in milestones:
                if streak["current"] == m:
                    _award_achievement(db, req.uid, f"streak_{m}", milestone_names.get(m, f"{m}-Day Streak"))

        # ── Award "First Step" achievement ──
        _award_achievement(db, req.uid, "first_step", "First Step")

        # ── Track micro-lesson completions (for "Micro Master" — 10 micro-lessons) ──
        if req.metadata.get("is_micro_lesson"):
            ml_ref = db.collection("users").document(req.uid).collection("stats").document("micro_lessons")
            ml_doc = ml_ref.get()
            count = (ml_doc.to_dict().get("count", 0) if ml_doc.exists else 0) + 1
            ml_ref.set({"count": count}, merge=True)
            if count >= 10:
                _award_achievement(db, req.uid, "micro_master", "Micro Master")

    # ── Module completion check ──
    if req.event_type == EventType.TASK_COMPLETED and req.course_id:
        _check_module_completion(db, req.uid, req.course_id, req.task_id)

    # Comeback XP bonus
    if old_state == UserState.DISENGAGED and new_state == UserState.RETURNING:
        _add_xp(db, req.uid, 25, "comeback_bonus")
        _award_achievement(db, req.uid, "comeback_kid", "Comeback Kid")

    # Time-based achievements
    if req.event_type == EventType.TASK_COMPLETED:
        hour = _now().hour
        if hour >= 23 or hour < 4:
            _award_achievement(db, req.uid, "night_owl", "Night Owl")
        if 4 <= hour < 7:
            _award_achievement(db, req.uid, "early_bird", "Early Bird")

    return {
        "uid": req.uid,
        "previous_state": old_state.value,
        "current_state": new_state.value,
        "consecutive_misses": state_doc.consecutive_misses,
        "struggle_actions": struggle_actions,
    }


@router.get("/state/{uid}")
async def get_state(uid: str):
    db = get_firestore_db()
    doc = db.collection("users").document(uid).collection("state").document("current").get()

    if not doc.exists:
        return StateResponse(
            uid=uid,
            current_state=UserState.ON_TRACK,
            last_transition=_now().isoformat(),
            consecutive_misses=0,
        )

    data = doc.to_dict()
    return StateResponse(
        uid=uid,
        current_state=UserState(data.get("current_state", "ON_TRACK")),
        last_transition=str(data.get("last_transition", "")),
        consecutive_misses=data.get("consecutive_misses", 0),
    )


@router.get("/struggles/{uid}/{course_id}")
async def get_module_struggles(uid: str, course_id: str):
    """Get all modules the user is struggling with."""
    db = get_firestore_db()
    docs = (
        db.collection("users").document(uid)
        .collection("courses").document(course_id)
        .collection("module_struggles")
        .where("is_struggling", "==", True)
        .get()
    )
    return {"struggles": [d.to_dict() for d in docs]}
