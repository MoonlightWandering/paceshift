from __future__ import annotations

from datetime import datetime
from pydantic import BaseModel, Field

from enum import Enum

from app.models.schemas import (
    CharacterId,
    ModuleInfo,
    NotificationType,
    TaskStatus,
    UserState,
)


# ── Auth ────────────────────────────────────────────────────
class RegisterRequest(BaseModel):
    uid: str
    name: str
    email: str
    timezone: str = "UTC"


class LoginRequest(BaseModel):
    uid: str


# ── Course Upload ───────────────────────────────────────────
class CourseUploadRequest(BaseModel):
    uid: str
    source_url: str | None = None
    raw_text: str | None = None


class CourseResponse(BaseModel):
    course_id: str
    modules: list[ModuleInfo]


# ── Schedule ────────────────────────────────────────────────
class GenerateScheduleRequest(BaseModel):
    uid: str
    course_id: str
    weekly_hours: float = 10.0
    goal_date: str | None = None  # YYYY-MM-DD


class ReplanRequest(BaseModel):
    uid: str
    course_id: str
    trigger: UserState
    module_id: str | None = None  # For struggle-targeted replanning
    performance_insights: dict | None = None  # Analytics-driven adjustments


class TodayTasksResponse(BaseModel):
    tasks: list[dict]
    character_message: str = ""


# ── Orchestrator ────────────────────────────────────────────
class EventType(str, Enum):
    TASK_COMPLETED = "task_completed"
    TASK_SKIPPED = "task_skipped"
    APP_OPENED = "app_opened"
    SESSION_STARTED = "session_started"
    SESSION_ENDED = "session_ended"
    QUIZ_COMPLETED = "quiz_completed"


class OrchestratorEventRequest(BaseModel):
    uid: str
    event_type: EventType
    course_id: str | None = None
    task_id: str | None = None
    metadata: dict = Field(default_factory=dict)
    timestamp: datetime = Field(default_factory=datetime.utcnow)


class StateResponse(BaseModel):
    uid: str
    current_state: UserState
    last_transition: str
    consecutive_misses: int


# ── Content ─────────────────────────────────────────────────
class MicroLessonRequest(BaseModel):
    uid: str
    course_id: str
    module_id: str


class DailyQuestRequest(BaseModel):
    uid: str
    course_id: str


class SupplementRequest(BaseModel):
    uid: str
    course_id: str
    module_id: str
    topic: str


# ── Engagement ──────────────────────────────────────────────
class NotificationRequest(BaseModel):
    uid: str
    notification_type: NotificationType
    context: dict = Field(default_factory=dict)


class SwitchCharacterRequest(BaseModel):
    uid: str
    character: CharacterId


# ── XP / Achievements ──────────────────────────────────────
class XPUpdate(BaseModel):
    uid: str
    amount: int
    reason: str


class PerformanceReplanRequest(BaseModel):
    """Triggered by analytics agent to adjust schedule based on performance patterns."""
    uid: str
    course_id: str
    completion_rate: float
    avg_actual_minutes: float | None = None
    avg_estimated_minutes: float | None = None
    suggested_weekly_hours: float | None = None
    overestimation_weeks: int = 0
