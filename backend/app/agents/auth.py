"""Auth endpoints — user registration and login."""

from __future__ import annotations

from datetime import datetime

from fastapi import APIRouter, HTTPException

from app.firebase import get_firestore_db
from app.models.requests import LoginRequest, RegisterRequest
from app.models.schemas import Streak, UserPreferences, UserStateDoc, XP

router = APIRouter(prefix="/api/auth", tags=["auth"])


@router.post("/register")
async def register(req: RegisterRequest):
    db = get_firestore_db()
    user_ref = db.collection("users").document(req.uid)

    if user_ref.get().exists:
        raise HTTPException(status_code=409, detail="User already exists")

    user_ref.set(
        {
            "profile": {
                "uid": req.uid,
                "name": req.name,
                "email": req.email,
                "created_at": datetime.utcnow().isoformat(),
                "timezone": req.timezone,
            }
        }
    )

    # Initialize sub-documents
    user_ref.collection("preferences").document("main").set(
        UserPreferences().model_dump()
    )
    user_ref.collection("state").document("current").set(
        UserStateDoc().model_dump()
    )
    user_ref.collection("streak").document("current").set(Streak().model_dump())
    user_ref.collection("xp").document("current").set(XP().model_dump())

    return {"uid": req.uid, "status": "registered"}


@router.post("/login")
async def login(req: LoginRequest):
    db = get_firestore_db()
    user_ref = db.collection("users").document(req.uid)

    if not user_ref.get().exists:
        raise HTTPException(status_code=404, detail="User not found")

    # Update last app open
    user_ref.collection("state").document("current").set(
        {"last_app_open": datetime.utcnow().isoformat()}, merge=True
    )

    # Find if user has any courses
    courses = user_ref.collection("courses").limit(1).get()
    course_id = courses[0].id if courses else None

    return {"uid": req.uid, "status": "logged_in", "course_id": course_id}
