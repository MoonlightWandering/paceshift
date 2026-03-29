"""Content Agent — micro-lessons, daily quests, supplementary material."""

from __future__ import annotations

import json
import logging
import random
import uuid
from datetime import datetime

from fastapi import APIRouter, HTTPException

from app.firebase import get_firestore_db
from app.llm import llm_completion
from app.models.requests import DailyQuestRequest, MicroLessonRequest, SupplementRequest

router = APIRouter(prefix="/api/content", tags=["content"])
logger = logging.getLogger(__name__)


def _clean_json_response(raw: str) -> str:
    """Strip markdown code fences from LLM JSON responses."""
    cleaned = raw.strip()
    if cleaned.startswith("```"):
        cleaned = cleaned.split("\n", 1)[1] if "\n" in cleaned else cleaned[3:]
        if cleaned.endswith("```"):
            cleaned = cleaned[:-3]
        cleaned = cleaned.strip()
        if cleaned.startswith("json"):
            cleaned = cleaned[4:].strip()
    return cleaned


# ── Internal functions (callable by orchestrator) ───────────

async def _generate_micro_lessons_internal(
    uid: str, course_id: str, module_id: str,
) -> list[dict]:
    """Generate micro-lessons for a module and store them. Called by orchestrator on struggle detection."""
    db = get_firestore_db()

    course_doc = (
        db.collection("users")
        .document(uid)
        .collection("courses")
        .document(course_id)
        .get()
    )
    if not course_doc.exists:
        logger.warning(f"Course {course_id} not found for user {uid}")
        return []

    syllabus = course_doc.to_dict().get("syllabus", {})
    modules = syllabus.get("parsed_modules", [])
    target = next((m for m in modules if m["id"] == module_id), None)

    if not target:
        logger.warning(f"Module {module_id} not found in course {course_id}")
        return []

    prompt = (
        "Break the following course module into 3-5 micro-lessons, each under 10 minutes. "
        "The student is STRUGGLING with this topic, so start from basics and build up gradually. "
        "Return a JSON array with: "
        '{"id": "micro_1", "title": "...", "content": "...", "estimated_minutes": N, '
        '"quick_check_question": "..."}. '
        "Make content concise but educational. Include simple examples."
    )
    raw = await llm_completion(prompt, f"Module: {target['title']} — {target.get('description', '')}")
    cleaned = _clean_json_response(raw)

    try:
        lessons = json.loads(cleaned)
    except json.JSONDecodeError:
        lessons = [
            {
                "id": "micro_1",
                "title": f"Review: {target['title']}",
                "content": "Review the key concepts from this module.",
                "estimated_minutes": 8,
                "quick_check_question": f"What is the main idea of {target['title']}?",
            }
        ]

    # Store micro-lessons in Firestore
    db.collection("users").document(uid).collection("courses").document(course_id).collection(
        "micro_lessons"
    ).document(module_id).set(
        {
            "module_id": module_id,
            "module_title": target["title"],
            "lessons": lessons,
            "generated_at": datetime.utcnow().isoformat(),
            "trigger": "struggle_detection",
        }
    )

    logger.info(f"Auto-generated {len(lessons)} micro-lessons for {uid}/{module_id}")
    return lessons


async def _generate_supplement_internal(
    uid: str, course_id: str, module_id: str, topic: str,
) -> str:
    """Generate supplementary material and store it. Called by orchestrator on low quiz scores."""
    prompt = (
        "Generate a supplementary explanation for a student struggling with the topic below. "
        "The student has scored poorly on quizzes for this topic. "
        "Include: 1) A simplified explanation starting from basics, 2) An analogy, "
        "3) A worked example, 4) Key takeaways (bullet points). "
        "Keep it concise and helpful."
    )
    explanation = await llm_completion(prompt, f"Topic: {topic}", max_tokens=800)

    db = get_firestore_db()
    db.collection("users").document(uid).collection("courses").document(course_id).collection(
        "supplements"
    ).document(module_id).set(
        {
            "module_id": module_id,
            "topic": topic,
            "supplement": explanation,
            "generated_at": datetime.utcnow().isoformat(),
            "trigger": "low_quiz_score",
        }
    )

    logger.info(f"Auto-generated supplement for {uid}/{module_id}")
    return explanation


# ── HTTP Endpoints ──────────────────────────────────────────

@router.post("/micro-lessons")
async def generate_micro_lessons(req: MicroLessonRequest):
    lessons = await _generate_micro_lessons_internal(req.uid, req.course_id, req.module_id)
    if not lessons:
        raise HTTPException(status_code=404, detail="Could not generate micro-lessons")
    return {"module_id": req.module_id, "micro_lessons": lessons}


@router.post("/daily-quest")
async def generate_daily_quest(req: DailyQuestRequest):
    db = get_firestore_db()

    # Get current module context
    plan_doc = (
        db.collection("users")
        .document(req.uid)
        .collection("courses")
        .document(req.course_id)
        .collection("active_plan")
        .document("current")
        .get()
    )

    topic = "your current topic"
    if plan_doc.exists:
        tasks = plan_doc.to_dict().get("tasks", [])
        today = datetime.utcnow().strftime("%Y-%m-%d")
        today_tasks = [t for t in tasks if t.get("scheduled_date") == today]
        if today_tasks:
            topic = today_tasks[0].get("module_title", topic)

    quest_types = [
        f'Summarize "{topic}" in 2 sentences.',
        f'Teach the concept of "{topic}" to your rubber duck in 60 seconds.',
        f'Find one real-world example of "{topic}" and paste it here.',
        f'Write 3 quiz questions about "{topic}" and answer them.',
        f'Explain "{topic}" to a 10-year-old.',
    ]

    quest = random.choice(quest_types)

    return {
        "quest_id": f"quest_{uuid.uuid4().hex[:8]}",
        "topic": topic,
        "challenge": quest,
        "xp_reward": 15,
    }


@router.post("/supplement")
async def generate_supplement(req: SupplementRequest):
    explanation = await _generate_supplement_internal(req.uid, req.course_id, req.module_id, req.topic)
    return {
        "module_id": req.module_id,
        "topic": req.topic,
        "supplement": explanation,
    }


@router.get("/micro-lessons/{uid}/{course_id}/{module_id}")
async def get_stored_micro_lessons(uid: str, course_id: str, module_id: str):
    """Retrieve previously generated micro-lessons for a module."""
    db = get_firestore_db()
    doc = (
        db.collection("users").document(uid)
        .collection("courses").document(course_id)
        .collection("micro_lessons").document(module_id)
        .get()
    )
    if not doc.exists:
        raise HTTPException(status_code=404, detail="No micro-lessons found for this module")
    return doc.to_dict()


@router.get("/supplements/{uid}/{course_id}/{module_id}")
async def get_stored_supplement(uid: str, course_id: str, module_id: str):
    """Retrieve previously generated supplementary material for a module."""
    db = get_firestore_db()
    doc = (
        db.collection("users").document(uid)
        .collection("courses").document(course_id)
        .collection("supplements").document(module_id)
        .get()
    )
    if not doc.exists:
        raise HTTPException(status_code=404, detail="No supplement found for this module")
    return doc.to_dict()
