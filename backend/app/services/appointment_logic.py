"""Pure rules for appointments and follow-ups (Week 11)."""
from datetime import date, time
from typing import Optional

STATUSES = ("scheduled", "completed", "cancelled")


def bucket(status: str, visit_date: date, today: date) -> str:
    """'upcoming' = still to happen; everything else is history.
    A scheduled appointment whose day has passed is history too, so the app
    can ask the user to mark it completed or cancelled."""
    return "upcoming" if status == "scheduled" and visit_date >= today else "history"


def followup_error(visit_date: date, follow_up_date: Optional[date], follow_up_time: Optional[time]) -> Optional[str]:
    if follow_up_time is not None and follow_up_date is None:
        return "Choose a follow-up date as well as a follow-up time."
    if follow_up_date is not None and follow_up_date < visit_date:
        return "The follow-up date cannot be before the appointment date."
    return None


def can_change_status(current: str, new: str) -> Optional[str]:
    if new not in STATUSES:
        return "Unknown appointment status."
    if current == new:
        return f"This appointment is already {current}."
    return None
