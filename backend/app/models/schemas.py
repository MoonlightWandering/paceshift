from __future__ import annotations

from datetime import datetime
from enum import Enum
from pydantic import BaseModel, Field


class UserState(str, Enum):
    ON_TRACK = "ON_TRACK"
    SLIPPING = "SLIPPING"
    DISENGAGED = "DISENGAGED"
    RETURNING = "RETURNING"


class CharacterId(str, Enum):
    COACH_KAZE = "coach_kaze"
    CHILL_CHAD = "chill_chad"
    PROFESSOR_STERN = "professor_stern"
    LUNA = "luna"


class LeagueTier(str, Enum):
    BRONZE = "bronze"
    SILVER = "silver"
    GOLD = "gold"
    DIAMOND = "diamond"
    OBSIDIAN = "obsidian"


# ── User ────────────────────────────────────────────────────
class UserProfile(BaseModel):
    uid: str
    name: str
    email: str
    created_at: datetime = Field(default_factory=datetime.utcnow)
    timezone: str = "UTC"


class UserPreferences(BaseModel):
    character: CharacterId = CharacterId.COACH_KAZE
    daily_reminder_time: str = "09:00"
    weekly_hours: float = 10.0
    theme: str = "dark"


class Streak(BaseModel):
    current: int = 0
    longest: int = 0
    freeze_count: int = 0
    last_active_date: str | None = None


class XP(BaseModel):
    total: int = 0
    this_week: int = 0
    last_reset: str | None = None


class Achievement(BaseModel):
    id: str
    name: str
    earned_at: datetime = Field(default_factory=datetime.utcnow)


class UserStateDoc(BaseModel):
    current_state: UserState = UserState.ON_TRACK
    last_transition: datetime = Field(default_factory=datetime.utcnow)
    last_app_open: datetime = Field(default_factory=datetime.utcnow)
    consecutive_misses: int = 0


# ── Course / Schedule ───────────────────────────────────────
class ModuleInfo(BaseModel):
    id: str
    title: str
    description: str = ""
    estimated_hours: float = 1.0
    order: int = 0


class Syllabus(BaseModel):
    raw_text: str
    parsed_modules: list[ModuleInfo] = []
    source_url: str | None = None
    uploaded_at: datetime = Field(default_factory=datetime.utcnow)


class TaskStatus(str, Enum):
    PENDING = "pending"
    COMPLETED = "completed"
    SKIPPED = "skipped"


class ScheduledTask(BaseModel):
    id: str
    module_id: str
    module_title: str
    description: str = ""
    scheduled_date: str  # YYYY-MM-DD
    estimated_minutes: int = 30
    status: TaskStatus = TaskStatus.PENDING
    order: int = 0


class ActivePlan(BaseModel):
    course_id: str
    modules: list[ModuleInfo] = []
    tasks: list[ScheduledTask] = []
    current_index: int = 0
    created_at: datetime = Field(default_factory=datetime.utcnow)
    version: int = 1


class PlanVersion(BaseModel):
    version: int
    plan_snapshot: dict
    created_at: datetime = Field(default_factory=datetime.utcnow)
    trigger_reason: str = "initial"


class ModuleProgress(BaseModel):
    module_id: str
    status: TaskStatus = TaskStatus.PENDING
    started_at: datetime | None = None
    completed_at: datetime | None = None
    score: float | None = None
    attempts: int = 0


class ModuleStruggleData(BaseModel):
    """Tracks per-module struggle signals for auto-detection."""
    module_id: str
    module_title: str = ""
    skip_count: int = 0
    quiz_scores: list[float] = Field(default_factory=list)
    avg_quiz_score: float | None = None
    is_struggling: bool = False
    micro_lessons_generated: bool = False
    timeline_extended: bool = False


class PerformanceInsights(BaseModel):
    """Analytics-derived insights fed back into the replanning engine."""
    completion_rate: float = 1.0
    avg_actual_minutes: float | None = None
    avg_estimated_minutes: float | None = None
    overestimation_weeks: int = 0
    suggested_weekly_hours: float | None = None
    best_day: str | None = None
    best_time: str | None = None


# ── Notifications ───────────────────────────────────────────
class NotificationType(str, Enum):
    MORNING_REMINDER = "morning_reminder"
    STREAK_MILESTONE = "streak_milestone"
    STREAK_AT_RISK = "streak_at_risk"
    MISSED_SESSION = "missed_session"
    COMEBACK = "comeback"
    CELEBRATION = "celebration"
    NUCLEAR = "nuclear"


class Notification(BaseModel):
    id: str
    character: CharacterId
    message: str
    type: NotificationType
    sent_at: datetime = Field(default_factory=datetime.utcnow)
    opened: bool = False


# ── Engagement Characters ───────────────────────────────────
CHARACTER_DEFINITIONS: dict[CharacterId, dict] = {
    CharacterId.COACH_KAZE: {
        "name": "Coach Kaze",
        "personality_prompt": (
            "You are Coach Kaze, an intense anime-style mentor. "
            "You speak with dramatic energy. You reference training arcs, power-ups, "
            "and never giving up. You use fire emojis. You believe every student has "
            "hidden potential. Keep messages under 280 characters."
        ),
        "avatar_asset": "assets/characters/coach_kaze.json",
        "notification_tone": "dramatic",
    },
    CharacterId.CHILL_CHAD: {
        "name": "Chill Chad",
        "personality_prompt": (
            "You are Chill Chad, the most relaxed tutor alive. "
            "You use lowercase, say 'no cap', 'ez', 'king/queen'. You never guilt-trip. "
            "You make everything sound easy and achievable. Keep messages under 280 chars."
        ),
        "avatar_asset": "assets/characters/chill_chad.json",
        "notification_tone": "casual",
    },
    CharacterId.PROFESSOR_STERN: {
        "name": "Professor Stern",
        "personality_prompt": (
            "You are Professor Stern, a formal and slightly sardonic academic. "
            "You use dry humor and subtle passive-aggression for missed sessions. "
            "But you give genuine, warm praise for real accomplishments. No emojis except "
            "occasionally a single 📎. Keep messages under 280 characters."
        ),
        "avatar_asset": "assets/characters/professor_stern.json",
        "notification_tone": "formal",
    },
    CharacterId.LUNA: {
        "name": "Luna",
        "personality_prompt": (
            "You are Luna, a warm and encouraging mentor with big sister energy. "
            "You celebrate every small win. You never guilt-trip. You acknowledge "
            "that life is hard. You use 💛 and ✨. Keep under 280 characters."
        ),
        "avatar_asset": "assets/characters/luna.json",
        "notification_tone": "warm",
    },
}


# ── Analytics ───────────────────────────────────────────────
class UserAnalytics(BaseModel):
    best_day: str | None = None
    best_time: str | None = None
    avg_session_mins: float = 0.0
    overestimation_score: float = 0.0
    completion_rate: float = 0.0
    overestimation_weeks: int = 0
    suggested_weekly_hours: float | None = None


class InterventionLog(BaseModel):
    timestamp: datetime = Field(default_factory=datetime.utcnow)
    from_state: UserState
    to_state: UserState
    action_taken: str
    agent: str


# ── Leagues ─────────────────────────────────────────────────
class LeagueMember(BaseModel):
    uid: str
    display_name: str
    xp_this_week: int = 0
    rank: int = 0


class League(BaseModel):
    league_id: str
    tier: LeagueTier
    week_start: datetime
    members: list[LeagueMember] = []
