"""Schedule Agent — syllabus parsing, plan generation, replanning, performance-based adjustments."""

from __future__ import annotations

import logging
import uuid
from datetime import datetime, timedelta

from fastapi import APIRouter, HTTPException, UploadFile, File

from app.firebase import get_firestore_db
from app.llm import llm_completion
from app.models.requests import (
    CourseUploadRequest,
    GenerateScheduleRequest,
    PerformanceReplanRequest,
    ReplanRequest,
    TodayTasksResponse,
)
from app.models.schemas import (
    ActivePlan,
    ModuleInfo,
    ScheduledTask,
    TaskStatus,
    UserState,
)

router = APIRouter(prefix="/api/schedule", tags=["schedule"])
logger = logging.getLogger(__name__)


# ── Syllabus Parsing ────────────────────────────────────────

async def _parse_syllabus_text(text: str) -> list[ModuleInfo]:
    """Use LLM to extract structured modules from raw syllabus text."""
    prompt = (
        "Extract a structured list of course modules from the following syllabus text. "
        "Return ONLY a JSON array where each element has: "
        '{"id": "mod_1", "title": "...", "description": "...", "estimated_hours": N, "order": N}. '
        "Be concise. Estimate hours realistically."
    )
    raw = await llm_completion(prompt, text, max_tokens=1500)

    import json

    # Strip markdown code fences if present
    cleaned = raw.strip()
    if cleaned.startswith("```"):
        cleaned = cleaned.split("\n", 1)[1] if "\n" in cleaned else cleaned[3:]
        if cleaned.endswith("```"):
            cleaned = cleaned[:-3]
        cleaned = cleaned.strip()
        if cleaned.startswith("json"):
            cleaned = cleaned[4:].strip()

    modules_raw = json.loads(cleaned)
    return [ModuleInfo(**m) for m in modules_raw]


async def _parse_pdf(file_bytes: bytes) -> str:
    from PyPDF2 import PdfReader
    import io

    reader = PdfReader(io.BytesIO(file_bytes))
    text = ""
    for page in reader.pages:
        page_text = page.extract_text()
        if page_text:
            text += page_text + "\n"
    return text


async def _parse_url(url: str) -> str:
    import httpx
    from bs4 import BeautifulSoup

    async with httpx.AsyncClient(timeout=15.0) as client:
        resp = await client.get(url)
        resp.raise_for_status()
    soup = BeautifulSoup(resp.text, "html.parser")
    for tag in soup(["script", "style", "nav", "footer", "header"]):
        tag.decompose()
    return soup.get_text(separator="\n", strip=True)[:8000]


# ── Schedule Generation ─────────────────────────────────────

def _generate_tasks(
    modules: list[ModuleInfo],
    weekly_hours: float,
    start_date: datetime,
    goal_date: datetime | None,
) -> list[ScheduledTask]:
    """Distribute modules across days based on weekly hour budget."""
    daily_minutes = int((weekly_hours / 7) * 60)
    tasks: list[ScheduledTask] = []
    current_date = start_date
    day_minutes_used = 0

    for mod in sorted(modules, key=lambda m: m.order):
        mod_minutes = int(mod.estimated_hours * 60)
        chunks = max(1, mod_minutes // daily_minutes) if daily_minutes > 0 else 1
        chunk_size = mod_minutes // chunks

        for i in range(chunks):
            if day_minutes_used + chunk_size > daily_minutes and day_minutes_used > 0:
                current_date += timedelta(days=1)
                day_minutes_used = 0

            tasks.append(
                ScheduledTask(
                    id=f"task_{uuid.uuid4().hex[:8]}",
                    module_id=mod.id,
                    module_title=mod.title,
                    description=f"Study: {mod.title} (part {i + 1}/{chunks})"
                    if chunks > 1
                    else f"Study: {mod.title}",
                    scheduled_date=current_date.strftime("%Y-%m-%d"),
                    estimated_minutes=chunk_size,
                    order=len(tasks),
                )
            )
            day_minutes_used += chunk_size

    return tasks


# ── Replanning Engine ───────────────────────────────────────

async def _apply_replan(req: ReplanRequest):
    db = get_firestore_db()
    plan_ref = (
        db.collection("users")
        .document(req.uid)
        .collection("courses")
        .document(req.course_id)
        .collection("active_plan")
        .document("current")
    )

    doc = plan_ref.get()
    if not doc.exists:
        return

    plan_data = doc.to_dict()
    tasks_raw = plan_data.get("tasks", [])

    if req.trigger == UserState.SLIPPING:
        # Reduce next pending session by 30%, redistribute
        for t in tasks_raw:
            if t.get("status") == TaskStatus.PENDING.value:
                t["estimated_minutes"] = max(10, int(t["estimated_minutes"] * 0.7))
                break

    elif req.trigger == UserState.DISENGAGED:
        # Freeze all overdue items
        today = datetime.utcnow().strftime("%Y-%m-%d")
        for t in tasks_raw:
            if t.get("status") == TaskStatus.PENDING.value and t.get("scheduled_date", "") < today:
                t["status"] = TaskStatus.SKIPPED.value

    elif req.trigger == UserState.RETURNING:
        # Create welcome-back micro-session
        today = datetime.utcnow().strftime("%Y-%m-%d")
        # Find last completed module title
        last_title = "your last topic"
        for t in reversed(tasks_raw):
            if t.get("status") == TaskStatus.COMPLETED.value:
                last_title = t.get("module_title", last_title)
                break

        welcome_task = ScheduledTask(
            id=f"task_{uuid.uuid4().hex[:8]}",
            module_id="welcome_back",
            module_title="Welcome Back Review",
            description=f"Quick 15-min review of {last_title} before moving on",
            scheduled_date=today,
            estimated_minutes=15,
            order=-1,
        )
        tasks_raw.insert(0, welcome_task.model_dump())

    # Save updated plan
    plan_data["tasks"] = tasks_raw
    plan_data["version"] = plan_data.get("version", 1) + 1
    plan_ref.set(plan_data, merge=True)

    # Archive version
    db.collection("users").document(req.uid).collection("courses").document(
        req.course_id
    ).collection("plan_versions").add(
        {
            "version": plan_data["version"],
            "plan_snapshot": plan_data,
            "created_at": datetime.utcnow().isoformat(),
            "trigger_reason": req.trigger.value,
        }
    )


# ── Struggle-based Timeline Extension ──────────────────────

async def _extend_module_timeline(uid: str, course_id: str, module_id: str):
    """Extend timeline for a specific module the user is struggling with.

    Called by orchestrator when struggle is detected. Does three things:
    1. Increases estimated_minutes by 50% for pending tasks on this module
    2. Redistributes overflowing tasks to future days
    3. Inserts a review task before the next instance of this module
    """
    db = get_firestore_db()
    plan_ref = (
        db.collection("users")
        .document(uid)
        .collection("courses")
        .document(course_id)
        .collection("active_plan")
        .document("current")
    )

    doc = plan_ref.get()
    if not doc.exists:
        logger.warning(f"No plan found for {uid}/{course_id} — cannot extend timeline")
        return

    plan_data = doc.to_dict()
    tasks_raw = plan_data.get("tasks", [])
    today = datetime.utcnow().strftime("%Y-%m-%d")
    modified = False

    # Find the first pending task for this module to insert review before it
    first_pending_idx = None
    module_title = ""

    for i, t in enumerate(tasks_raw):
        if t.get("module_id") == module_id and t.get("status") == TaskStatus.PENDING.value:
            if first_pending_idx is None:
                first_pending_idx = i
                module_title = t.get("module_title", "this topic")

            # Extend estimated time by 50%
            old_mins = t.get("estimated_minutes", 30)
            t["estimated_minutes"] = max(15, int(old_mins * 1.5))
            modified = True

    # Insert a review task before the struggling module
    if first_pending_idx is not None:
        review_task = ScheduledTask(
            id=f"task_{uuid.uuid4().hex[:8]}",
            module_id=module_id,
            module_title=f"Review: {module_title}",
            description=f"Review key concepts from {module_title} before continuing",
            scheduled_date=tasks_raw[first_pending_idx].get("scheduled_date", today),
            estimated_minutes=15,
            order=first_pending_idx,
        )
        tasks_raw.insert(first_pending_idx, review_task.model_dump())
        modified = True

    if modified:
        # Redistribute overflowing tasks to maintain daily budget
        tasks_raw = _redistribute_tasks(tasks_raw, today)

        plan_data["tasks"] = tasks_raw
        plan_data["version"] = plan_data.get("version", 1) + 1
        plan_ref.set(plan_data, merge=True)

        # Archive
        db.collection("users").document(uid).collection("courses").document(
            course_id
        ).collection("plan_versions").add(
            {
                "version": plan_data["version"],
                "plan_snapshot": plan_data,
                "created_at": datetime.utcnow().isoformat(),
                "trigger_reason": f"struggle_extension:{module_id}",
            }
        )

        logger.info(f"Extended timeline for {uid}/{module_id}: +50% time, added review task")


def _redistribute_tasks(tasks_raw: list[dict], start_date: str) -> list[dict]:
    """Redistribute tasks so no single day exceeds a reasonable budget.

    Assumes ~120 minutes max per day. Pushes overflow to subsequent days.
    """
    MAX_DAILY_MINUTES = 120
    day_load: dict[str, int] = {}

    for t in tasks_raw:
        if t.get("status") != TaskStatus.PENDING.value:
            continue
        date = t.get("scheduled_date", "")
        if date < start_date:
            continue
        day_load.setdefault(date, 0)
        day_load[date] += t.get("estimated_minutes", 30)

    # Find overloaded days and push excess tasks forward
    for t in tasks_raw:
        if t.get("status") != TaskStatus.PENDING.value:
            continue
        date = t.get("scheduled_date", "")
        if date < start_date:
            continue

        current_load = day_load.get(date, 0)
        if current_load > MAX_DAILY_MINUTES:
            task_mins = t.get("estimated_minutes", 30)
            # Push this task to the next day
            next_date = (datetime.strptime(date, "%Y-%m-%d") + timedelta(days=1)).strftime("%Y-%m-%d")
            day_load[date] = current_load - task_mins
            day_load.setdefault(next_date, 0)
            day_load[next_date] += task_mins
            t["scheduled_date"] = next_date

    return tasks_raw


# ── Performance-based Replanning ────────────────────────────

async def _apply_performance_replan(req: PerformanceReplanRequest):
    """Adjust schedule based on analytics-derived performance insights.

    Called by analytics agent when chronic patterns are detected:
    - Low completion rate → reduce task durations proportionally
    - Overestimation for 3+ weeks → auto-reduce weekly hours baseline
    - Session duration mismatch → adjust estimated_minutes to actuals
    """
    db = get_firestore_db()

    # Find the user's active course(s)
    courses = db.collection("users").document(req.uid).collection("courses").limit(5).get()
    if not courses:
        return

    for course_doc in courses:
        cid = course_doc.id
        if req.course_id and cid != req.course_id:
            continue

        plan_ref = (
            db.collection("users")
            .document(req.uid)
            .collection("courses")
            .document(cid)
            .collection("active_plan")
            .document("current")
        )

        doc = plan_ref.get()
        if not doc.exists:
            continue

        plan_data = doc.to_dict()
        tasks_raw = plan_data.get("tasks", [])
        modified = False

        # 1. Chronic overestimation: reduce all future task estimates
        if req.overestimation_weeks >= 3 and req.completion_rate < 0.4:
            reduction_factor = max(0.5, req.completion_rate + 0.1)  # At least 50% of original
            for t in tasks_raw:
                if t.get("status") == TaskStatus.PENDING.value:
                    old_mins = t.get("estimated_minutes", 30)
                    t["estimated_minutes"] = max(10, int(old_mins * reduction_factor))
            modified = True
            logger.info(
                f"Performance replan for {req.uid}: reduced tasks by {(1 - reduction_factor) * 100:.0f}% "
                f"(completion_rate={req.completion_rate}, overestimation_weeks={req.overestimation_weeks})"
            )

        # 2. Adjust estimates based on actual session durations
        if req.avg_actual_minutes and req.avg_estimated_minutes:
            ratio = req.avg_actual_minutes / req.avg_estimated_minutes
            if abs(ratio - 1.0) > 0.2:  # More than 20% off → adjust
                for t in tasks_raw:
                    if t.get("status") == TaskStatus.PENDING.value:
                        old_mins = t.get("estimated_minutes", 30)
                        t["estimated_minutes"] = max(10, int(old_mins * ratio))
                modified = True
                logger.info(
                    f"Performance replan for {req.uid}: adjusted estimates by ratio {ratio:.2f} "
                    f"(actual={req.avg_actual_minutes}, estimated={req.avg_estimated_minutes})"
                )

        # 3. Update user's weekly hours preference if suggested
        if req.suggested_weekly_hours:
            db.collection("users").document(req.uid).collection("preferences").document(
                "main"
            ).set(
                {"weekly_hours": req.suggested_weekly_hours}, merge=True
            )
            logger.info(
                f"Updated weekly_hours for {req.uid} to {req.suggested_weekly_hours}"
            )

        if modified:
            today = datetime.utcnow().strftime("%Y-%m-%d")
            tasks_raw = _redistribute_tasks(tasks_raw, today)

            plan_data["tasks"] = tasks_raw
            plan_data["version"] = plan_data.get("version", 1) + 1
            plan_ref.set(plan_data, merge=True)

            # Archive
            db.collection("users").document(req.uid).collection("courses").document(
                cid
            ).collection("plan_versions").add(
                {
                    "version": plan_data["version"],
                    "plan_snapshot": plan_data,
                    "created_at": datetime.utcnow().isoformat(),
                    "trigger_reason": f"performance_replan:cr={req.completion_rate}",
                }
            )

    # Log the performance intervention
    db.collection("users").document(req.uid).collection("intervention_logs").add(
        {
            "timestamp": datetime.utcnow().isoformat(),
            "from_state": "analytics_triggered",
            "to_state": "schedule_adjusted",
            "action_taken": (
                f"performance_replan: completion_rate={req.completion_rate}, "
                f"overestimation_weeks={req.overestimation_weeks}, "
                f"suggested_hours={req.suggested_weekly_hours}"
            ),
            "agent": "schedule",
        }
    )


# ── Endpoints ───────────────────────────────────────────────

@router.post("/upload")
async def upload_course(req: CourseUploadRequest):
    db = get_firestore_db()

    if req.raw_text:
        text = req.raw_text
    elif req.source_url:
        text = await _parse_url(req.source_url)
    else:
        raise HTTPException(status_code=400, detail="Provide raw_text or source_url")

    modules = await _parse_syllabus_text(text)
    course_id = f"course_{uuid.uuid4().hex[:8]}"

    # Store syllabus
    db.collection("users").document(req.uid).collection("courses").document(course_id).set(
        {
            "syllabus": {
                "raw_text": text[:5000],
                "parsed_modules": [m.model_dump() for m in modules],
                "source_url": req.source_url,
                "uploaded_at": datetime.utcnow().isoformat(),
            }
        }
    )

    return {"course_id": course_id, "modules": [m.model_dump() for m in modules]}


@router.post("/upload-pdf")
async def upload_pdf(uid: str, file: UploadFile = File(...)):
    contents = await file.read()
    text = await _parse_pdf(contents)
    # Reuse the text-based upload flow
    from app.models.requests import CourseUploadRequest

    return await upload_course(CourseUploadRequest(uid=uid, raw_text=text))


@router.post("/generate")
async def generate_schedule(req: GenerateScheduleRequest):
    db = get_firestore_db()

    # Fetch parsed modules
    course_ref = (
        db.collection("users")
        .document(req.uid)
        .collection("courses")
        .document(req.course_id)
    )
    course_doc = course_ref.get()
    if not course_doc.exists:
        raise HTTPException(status_code=404, detail="Course not found")

    syllabus = course_doc.to_dict().get("syllabus", {})
    modules = [ModuleInfo(**m) for m in syllabus.get("parsed_modules", [])]

    if not modules:
        raise HTTPException(status_code=400, detail="No parsed modules found")

    goal = datetime.strptime(req.goal_date, "%Y-%m-%d") if req.goal_date else None
    tasks = _generate_tasks(modules, req.weekly_hours, datetime.utcnow(), goal)

    plan = ActivePlan(
        course_id=req.course_id,
        modules=modules,
        tasks=tasks,
        version=1,
    )

    # Store active plan
    course_ref.collection("active_plan").document("current").set(plan.model_dump())

    # Archive v1
    course_ref.collection("plan_versions").add(
        {
            "version": 1,
            "plan_snapshot": plan.model_dump(),
            "created_at": datetime.utcnow().isoformat(),
            "trigger_reason": "initial",
        }
    )

    return {"plan": plan.model_dump()}


@router.post("/replan")
async def replan(req: ReplanRequest):
    await _apply_replan(req)
    return {"status": "replanned", "trigger": req.trigger.value}


@router.post("/replan/performance")
async def performance_replan(req: PerformanceReplanRequest):
    """Trigger performance-based schedule adjustment from analytics insights."""
    await _apply_performance_replan(req)
    return {
        "status": "performance_replanned",
        "completion_rate": req.completion_rate,
        "overestimation_weeks": req.overestimation_weeks,
        "suggested_weekly_hours": req.suggested_weekly_hours,
    }


@router.get("/today/{uid}")
async def get_today_tasks(uid: str, course_id: str | None = None):
    db = get_firestore_db()
    today = datetime.utcnow().strftime("%Y-%m-%d")

    # If no course_id, get first course
    if not course_id:
        courses = db.collection("users").document(uid).collection("courses").limit(1).get()
        if not courses:
            return TodayTasksResponse(tasks=[], character_message="No courses yet!")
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
        return TodayTasksResponse(tasks=[], character_message="No plan yet!")

    plan_data = plan_doc.to_dict()
    tasks = [t for t in plan_data.get("tasks", []) if t.get("scheduled_date") == today]

    return TodayTasksResponse(tasks=tasks, character_message="Let's get it! 🔥")
