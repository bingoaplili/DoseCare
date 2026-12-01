"""Notification plan for the phone's local notifications (Feature 4/5)."""
from datetime import datetime

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from ..core.deps import get_current_user
from ..database.database import get_db
from ..models.user import User
from ..schemas.reminders import NotificationPlanOut
from ..services import reminder_service

router = APIRouter(prefix="/reminders", tags=["reminders"])


@router.get("/plan", response_model=NotificationPlanOut)
def plan(
    now: datetime = Query(description="The phone's current local time, e.g. 2026-11-27T18:30:00 (no timezone)"),
    horizon_days: int = Query(default=7, ge=1, le=14),
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    """Upcoming notifications (one hour before + at the time) using the ACTIVE medicine name."""
    return reminder_service.build_user_plan(db, user.id, now.replace(tzinfo=None), horizon_days)
