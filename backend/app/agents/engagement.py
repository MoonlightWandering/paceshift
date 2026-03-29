"""Engagement Agent — character system, notifications, humor engine, FCM push."""

from __future__ import annotations

import logging
import uuid
from datetime import datetime

from fastapi import APIRouter, HTTPException
from firebase_admin import messaging as fcm

from app.firebase import get_firestore_db
from app.llm import llm_completion
from app.models.requests import NotificationRequest, SwitchCharacterRequest
from app.models.schemas import (
    CHARACTER_DEFINITIONS,
    CharacterId,
    Notification,
    NotificationType,
)

log = logging.getLogger(__name__)

router = APIRouter(prefix="/api/engagement", tags=["engagement"])

# ── Notification templates per type ─────────────────────────
_NOTIFICATION_CONTEXT: dict[NotificationType, str] = {
    NotificationType.MORNING_REMINDER: (
        "Generate a morning study reminder. The student's scheduled study session is approaching. "
        "Be motivating and brief."
    ),
    NotificationType.STREAK_MILESTONE: (
        "The student just hit a streak milestone! Celebrate their consistency. "
        "Mention the streak count from the context if available."
    ),
    NotificationType.STREAK_AT_RISK: (
        "The student's streak is about to break! Create urgency but stay in character. "
        "Mention hours remaining if available in context."
    ),
    NotificationType.MISSED_SESSION: (
        "The student missed their study session. React in character — "
        "some characters are understanding, others are sarcastic."
    ),
    NotificationType.COMEBACK: (
        "The student is returning after an absence! Welcome them back warmly. "
        "Don't guilt-trip. Make them excited to continue."
    ),
    NotificationType.CELEBRATION: (
        "The student completed a module or hit a milestone! Celebrate big! "
        "Reference the achievement from context if available."
    ),
    NotificationType.NUCLEAR: (
        "The student has been inactive for 7+ days. This is the FINAL notification. "
        "Say something like 'I'll stop bothering you. Come back when you're ready.' "
        "in your character's voice. Make it bittersweet to trigger FOMO."
    ),
}


async def _get_user_character(db, uid: str) -> CharacterId:
    pref_doc = db.collection("users").document(uid).collection("preferences").document("main").get()
    if pref_doc.exists:
        char_str = pref_doc.to_dict().get("character", CharacterId.COACH_KAZE.value)
        return CharacterId(char_str)
    return CharacterId.COACH_KAZE


async def _generate_character_message(
    character_id: CharacterId,
    notification_type: NotificationType,
    extra_context: dict,
) -> str:
    char_def = CHARACTER_DEFINITIONS[character_id]
    system_prompt = char_def["personality_prompt"]
    user_msg = _NOTIFICATION_CONTEXT.get(
        notification_type, "Generate a brief motivational message for a student."
    )
    if extra_context:
        user_msg += f" Context: {extra_context}"

    return await llm_completion(system_prompt, user_msg, max_tokens=100)


async def _get_fcm_token(db, uid: str) -> str | None:
    """Retrieve the user's stored FCM device token."""
    pref_doc = (
        db.collection("users").document(uid)
        .collection("preferences").document("main").get()
    )
    if pref_doc.exists:
        return pref_doc.to_dict().get("fcm_token")
    return None


def _send_push(token: str, title: str, body: str, data: dict | None = None):
    """Send a real FCM push notification to a device."""
    message = fcm.Message(
        notification=fcm.Notification(title=title, body=body),
        data={k: str(v) for k, v in (data or {}).items()},
        token=token,
    )
    try:
        response = fcm.send(message)
        log.info("FCM sent: %s", response)
        return response
    except Exception as e:
        log.warning("FCM send failed for token %s: %s", token[:20], e)
        return None


# ── Endpoints ───────────────────────────────────────────────

@router.post("/notification")
async def send_notification(req: NotificationRequest):
    db = get_firestore_db()
    character_id = await _get_user_character(db, req.uid)
    char_def = CHARACTER_DEFINITIONS[character_id]
    message = await _generate_character_message(character_id, req.notification_type, req.context)

    notif = Notification(
        id=f"notif_{uuid.uuid4().hex[:8]}",
        character=character_id,
        message=message,
        type=req.notification_type,
    )

    # Store notification in Firestore
    db.collection("users").document(req.uid).collection("notifications").add(notif.model_dump())

    # Send real FCM push to device
    fcm_token = await _get_fcm_token(db, req.uid)
    push_sent = False
    if fcm_token:
        title = f"{char_def['name']} says..."
        result = _send_push(
            token=fcm_token,
            title=title,
            body=message,
            data={
                "type": req.notification_type.value,
                "character": character_id.value,
                "notification_id": notif.id,
            },
        )
        push_sent = result is not None

    return {**notif.model_dump(), "push_sent": push_sent}


@router.post("/register-token")
async def register_fcm_token(uid: str, token: str):
    """Store or update a user's FCM device token."""
    db = get_firestore_db()
    db.collection("users").document(uid).collection("preferences").document("main").set(
        {"fcm_token": token}, merge=True
    )
    return {"uid": uid, "registered": True}


@router.get("/characters")
async def list_characters():
    return {
        cid.value: {
            "name": cdef["name"],
            "avatar_asset": cdef["avatar_asset"],
            "notification_tone": cdef["notification_tone"],
        }
        for cid, cdef in CHARACTER_DEFINITIONS.items()
    }


@router.put("/character")
async def switch_character(req: SwitchCharacterRequest):
    db = get_firestore_db()
    db.collection("users").document(req.uid).collection("preferences").document("main").set(
        {"character": req.character.value}, merge=True
    )
    return {"uid": req.uid, "character": req.character.value}


@router.post("/tip")
async def get_character_tip(uid: str, topic: str = "today's study material"):
    """Tap the character bubble to get a contextual tip."""
    db = get_firestore_db()
    character_id = await _get_user_character(db, uid)
    char_def = CHARACTER_DEFINITIONS[character_id]

    tip = await llm_completion(
        char_def["personality_prompt"],
        f"Give a quick study tip or encouragement about: {topic}",
        max_tokens=100,
    )

    return {"character": character_id.value, "tip": tip}
