"""Analytics Agent — weekly insights, pattern detection, performance feedback loop."""

from __future__ import annotations

import logging
from collections import Counter
from datetime import datetime

from fastapi import APIRouter

from app.firebase import get_firestore_db
from app.models.schemas import LeagueTier

router = APIRouter(prefix="/api/analytics", tags=["analytics"])
logger = logging.getLogger(__name__)

# ── Thresholds ──────────────────────────────────────────────
CHRONIC_OVERESTIMATION_WEEKS = 3
CHRONIC_OVERESTIMATION_RATE = 0.40


def _compute_weekly_insights(tasks: list[dict]) -> dict:
    """Compute best day, best time, avg session from completed tasks."""
    day_counts: Counter[str] = Counter()
    hour_counts: Counter[int] = Counter()
    total_minutes = 0
    total_estimated = 0
    completed_count = 0

    for t in tasks:
        if t.get("status") == "completed":
            completed_count += 1
            total_minutes += t.get("actual_minutes", t.get("estimated_minutes", 0))
            total_estimated += t.get("estimated_minutes", 0)
            date_str = t.get("scheduled_date", "")
            if date_str:
                try:
                    dt = datetime.strptime(date_str, "%Y-%m-%d")
                    day_counts[dt.strftime("%A")] += 1
                except ValueError:
                    pass
            # Track time of day from completed_at
            completed_at = t.get("completed_at")
            if completed_at:
                try:
                    ct = datetime.fromisoformat(completed_at) if isinstance(completed_at, str) else completed_at
                    hour_counts[ct.hour] += 1
                except (ValueError, AttributeError):
                    pass

    best_day = day_counts.most_common(1)[0][0] if day_counts else None
    best_hour = hour_counts.most_common(1)[0][0] if hour_counts else None
    best_time = f"{best_hour:02d}:00" if best_hour is not None else None
    avg_session = (total_minutes / completed_count) if completed_count > 0 else 0
    avg_estimated = (total_estimated / completed_count) if completed_count > 0 else 0
    completion_rate = round(completed_count / len(tasks), 2) if tasks else 0

    return {
        "best_day": best_day,
        "best_time": best_time,
        "avg_session_mins": round(avg_session, 1),
        "avg_estimated_mins": round(avg_estimated, 1),
        "tasks_completed": completed_count,
        "total_tasks": len(tasks),
        "completion_rate": completion_rate,
    }


# ── Analytics Computation & Feedback ────────────────────────

async def _compute_and_store_insights(uid: str, course_id: str | None = None) -> dict:
    """Compute insights, store them, and check if performance feedback is needed."""
    db = get_firestore_db()

    if not course_id:
        courses = db.collection("users").document(uid).collection("courses").limit(1).get()
        if not courses:
            return {"message": "No courses found."}
        course_id = courses[0].id

    plan_doc = (
        db.collection("users")
        .document(uid)
        .collection("courses")
        .document(course_id)
        .collection("active_plan")
        .document("current")
        .get()
    )

    if not plan_doc.exists:
        return {"message": "No plan found."}

    tasks = plan_doc.to_dict().get("tasks", [])
    insights = _compute_weekly_insights(tasks)

    # Load historical analytics to track overestimation streak
    analytics_ref = db.collection("users").document(uid).collection("analytics").document("current")
    analytics_doc = analytics_ref.get()
    prev_overestimation_weeks = 0
    if analytics_doc.exists:
        prev_overestimation_weeks = analytics_doc.to_dict().get("overestimation_weeks", 0)

    # Check if this week is also an overestimation week
    if insights["completion_rate"] < CHRONIC_OVERESTIMATION_RATE:
        overestimation_weeks = prev_overestimation_weeks + 1
    else:
        overestimation_weeks = 0

    insights["overestimation_weeks"] = overestimation_weeks

    # Compute suggested weekly hours if chronically overestimating
    suggested_weekly_hours = None
    if overestimation_weeks >= CHRONIC_OVERESTIMATION_WEEKS:
        pref_doc = db.collection("users").document(uid).collection("preferences").document("main").get()
        current_hours = 10.0
        if pref_doc.exists:
            current_hours = pref_doc.to_dict().get("weekly_hours", 10.0)
        # Suggest reduction: multiply by completion rate + 10% buffer
        suggested_weekly_hours = round(current_hours * (insights["completion_rate"] + 0.1), 1)
        suggested_weekly_hours = max(2.0, suggested_weekly_hours)  # Floor at 2 hours
        insights["suggested_weekly_hours"] = suggested_weekly_hours
        insights["overestimation_warning"] = (
            f"You've completed less than {CHRONIC_OVERESTIMATION_RATE * 100:.0f}% of tasks "
            f"for {overestimation_weeks} consecutive weeks. "
            f"Suggesting reduced target: {suggested_weekly_hours} hours/week."
        )

    # Store computed analytics
    analytics_ref.set(
        {
            **insights,
            "computed_at": datetime.utcnow().isoformat(),
            "course_id": course_id,
        },
        merge=True,
    )

    # Store weekly snapshot for historical tracking
    db.collection("users").document(uid).collection("analytics_history").add(
        {
            **insights,
            "computed_at": datetime.utcnow().isoformat(),
            "course_id": course_id,
            "week_of": datetime.utcnow().strftime("%Y-W%W"),
        }
    )

    return insights


async def _trigger_performance_feedback(uid: str, course_id: str, insights: dict):
    """If analytics indicate chronic issues, push feedback to the schedule agent."""
    from app.models.requests import PerformanceReplanRequest
    from app.agents.schedule import _apply_performance_replan

    overestimation_weeks = insights.get("overestimation_weeks", 0)
    completion_rate = insights.get("completion_rate", 1.0)

    # Only trigger if there's meaningful data and a real problem
    if insights.get("total_tasks", 0) < 5:
        return None  # Not enough data

    should_trigger = (
        # Chronic overestimation
        (overestimation_weeks >= CHRONIC_OVERESTIMATION_WEEKS and completion_rate < CHRONIC_OVERESTIMATION_RATE)
        # Or significant mismatch between estimated and actual time
        or (
            insights.get("avg_estimated_mins", 0) > 0
            and insights.get("avg_session_mins", 0) > 0
            and abs(insights["avg_session_mins"] / insights["avg_estimated_mins"] - 1.0) > 0.3
        )
    )

    if not should_trigger:
        return None

    req = PerformanceReplanRequest(
        uid=uid,
        course_id=course_id,
        completion_rate=completion_rate,
        avg_actual_minutes=insights.get("avg_session_mins"),
        avg_estimated_minutes=insights.get("avg_estimated_mins"),
        suggested_weekly_hours=insights.get("suggested_weekly_hours"),
        overestimation_weeks=overestimation_weeks,
    )

    await _apply_performance_replan(req)
    logger.info(
        f"Performance feedback triggered for {uid}: "
        f"cr={completion_rate}, overest_weeks={overestimation_weeks}"
    )
    return req.model_dump()


# ── Endpoints ───────────────────────────────────────────────

@router.get("/{uid}/weekly")
async def weekly_insights(uid: str, course_id: str | None = None):
    insights = await _compute_and_store_insights(uid, course_id)
    return {"insights": insights}


@router.post("/{uid}/compute")
async def compute_and_apply_insights(uid: str, course_id: str | None = None):
    """Compute weekly insights AND trigger performance-based replanning if needed.

    This should be called weekly (e.g., via a scheduled job or BackgroundTask).
    """
    db = get_firestore_db()

    if not course_id:
        courses = db.collection("users").document(uid).collection("courses").limit(1).get()
        if not courses:
            return {"insights": {}, "feedback": None, "message": "No courses found."}
        course_id = courses[0].id

    insights = await _compute_and_store_insights(uid, course_id)

    # Resolve course_id for feedback (may have been looked up in compute)
    resolved_course_id = insights.get("course_id", course_id)
    if not resolved_course_id:
        courses = db.collection("users").document(uid).collection("courses").limit(1).get()
        resolved_course_id = courses[0].id if courses else None

    feedback = None
    if resolved_course_id:
        feedback = await _trigger_performance_feedback(uid, resolved_course_id, insights)

    return {
        "insights": insights,
        "feedback_triggered": feedback is not None,
        "feedback_details": feedback,
    }


@router.get("/{uid}/patterns")
async def behavior_patterns(uid: str):
    db = get_firestore_db()

    # Return both current analytics and history
    analytics_doc = (
        db.collection("users").document(uid).collection("analytics").document("current").get()
    )
    current = analytics_doc.to_dict() if analytics_doc.exists else {}

    # Get last 4 weeks of history
    history_docs = (
        db.collection("users").document(uid)
        .collection("analytics_history")
        .order_by("computed_at", direction="DESCENDING")
        .limit(4)
        .get()
    )
    history = [d.to_dict() for d in history_docs]

    # Get module struggle data
    courses = db.collection("users").document(uid).collection("courses").limit(1).get()
    struggles = []
    if courses:
        struggle_docs = (
            db.collection("users").document(uid)
            .collection("courses").document(courses[0].id)
            .collection("module_struggles")
            .where("is_struggling", "==", True)
            .get()
        )
        struggles = [d.to_dict() for d in struggle_docs]

    return {
        "current": current,
        "weekly_history": history,
        "active_struggles": struggles,
        "message": "Not enough data for pattern analysis yet." if not current else None,
    }


# ── Leaderboard ─────────────────────────────────────────────

@router.get("/leaderboard/{league}")
async def get_leaderboard(league: LeagueTier):
    db = get_firestore_db()
    league_docs = (
        db.collection("leagues")
        .where("tier", "==", league.value)
        .order_by("week_start", direction="DESCENDING")
        .limit(1)
        .get()
    )

    if not league_docs:
        return {"league": league.value, "members": []}

    data = league_docs[0].to_dict()
    members = sorted(data.get("members", []), key=lambda m: m.get("xp_this_week", 0), reverse=True)
    for i, m in enumerate(members):
        m["rank"] = i + 1

    return {"league": league.value, "members": members}


# ── XP & Achievements ──────────────────────────────────────

@router.get("/xp/{uid}")
async def get_xp(uid: str):
    db = get_firestore_db()
    xp_doc = db.collection("users").document(uid).collection("xp").document("current").get()
    if xp_doc.exists:
        return xp_doc.to_dict()
    return {"total": 0, "this_week": 0}


@router.get("/achievements/{uid}")
async def get_achievements(uid: str):
    db = get_firestore_db()
    docs = db.collection("users").document(uid).collection("achievements").get()
    return {"achievements": [d.to_dict() for d in docs]}


# ── Streak ──────────────────────────────────────────────────

@router.get("/streak/{uid}")
async def get_streak(uid: str):
    db = get_firestore_db()
    streak_doc = db.collection("users").document(uid).collection("streak").document("current").get()
    if streak_doc.exists:
        return streak_doc.to_dict()
    return {"current": 0, "longest": 0, "freeze_count": 0, "last_active_date": None}


# ── User Profile (for settings) ────────────────────────────

@router.get("/profile/{uid}")
async def get_profile(uid: str):
    db = get_firestore_db()
    profile_doc = db.collection("users").document(uid).get()
    if profile_doc.exists:
        data = profile_doc.to_dict()
        prefs_doc = db.collection("users").document(uid).collection("preferences").document("main").get()
        prefs = prefs_doc.to_dict() if prefs_doc.exists else {}
        return {**data, "preferences": prefs}
    return {"error": "User not found"}


@router.put("/profile/{uid}")
async def update_profile(uid: str, updates: dict):
    db = get_firestore_db()
    prefs = {}
    profile = {}
    pref_keys = {"character", "daily_reminder_time", "weekly_hours", "theme"}
    for k, v in updates.items():
        if k in pref_keys:
            prefs[k] = v
        else:
            profile[k] = v
    if profile:
        db.collection("users").document(uid).update(profile)
    if prefs:
        db.collection("users").document(uid).collection("preferences").document("main").set(prefs, merge=True)
    return {"status": "updated"}


# ── Skill Path (modules from active plan) ───────────────────

@router.get("/skill-path/{uid}")
async def get_skill_path(uid: str, course_id: str | None = None):
    db = get_firestore_db()
    if course_id:
        plan_ref = db.collection("users").document(uid).collection("courses").document(course_id).collection("active_plan").document("current")
        plan_doc = plan_ref.get()
        if plan_doc.exists:
            plan = plan_doc.to_dict()
            return _build_skill_path(plan)
    # Fall back: find first course
    courses = db.collection("users").document(uid).collection("courses").get()
    if not courses:
        return {"modules": [], "current_index": 0}
    cid = courses[0].id
    plan_doc = db.collection("users").document(uid).collection("courses").document(cid).collection("active_plan").document("current").get()
    if not plan_doc.exists:
        return {"modules": [], "current_index": 0}
    return _build_skill_path(plan_doc.to_dict())


def _build_skill_path(plan: dict) -> dict:
    tasks = plan.get("tasks", [])
    # Group tasks by module
    modules: list[dict] = []
    seen_modules: set[str] = set()
    current_index = 0
    found_current = False

    for t in tasks:
        mid = t.get("module_id", "")
        if mid in seen_modules:
            continue
        seen_modules.add(mid)
        status = t.get("status", "pending")
        is_completed = status == "completed"
        is_current = not is_completed and not found_current
        if is_current:
            current_index = len(modules)
            found_current = True
        modules.append({
            "module_id": mid,
            "title": t.get("module_title", mid),
            "is_completed": is_completed,
            "is_current": is_current,
        })

    return {"modules": modules, "current_index": current_index}
