"""Response shape for GET /reminders/plan."""
from datetime import date, datetime
from typing import List, Optional

from pydantic import BaseModel


class PlannedNotificationOut(BaseModel):
    id: int
    kind: str  # advance | main
    medicine_id: int
    slot: str
    dose_date: date
    fire_at: datetime  # device-local wall-clock time (no timezone offset)
    title: str
    body: str
    active_name: str
    active_strength: Optional[str] = None
    food_instruction: str = "any"
    prescribed_name: str
    prescription_id: Optional[int] = None


class NotificationPlanOut(BaseModel):
    generated_at: datetime
    horizon_days: int
    notifications: List[PlannedNotificationOut]
