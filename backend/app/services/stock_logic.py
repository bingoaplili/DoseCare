"""
Pure stock rules for Week 6 (no database, no FastAPI).

Predicts when a medicine will run out, and decides whether the user needs a
low-stock warning or a refill reminder. Kept free of third-party imports so
it is easy to unit test.
"""
from dataclasses import dataclass
from datetime import date, timedelta
from typing import Optional, Sequence

from .schedule_logic import weekday_matches

# How far ahead the prediction looks. Stock that lasts longer than this is
# simply treated as "plenty".
HORIZON_DAYS = 365
_EPSILON = 1e-9


@dataclass(frozen=True)
class RunoutEstimate:
    runout_date: Optional[date]  # first day a full dose can no longer be covered
    days_left: Optional[int]  # days from today until runout_date (0 = today)
    course_covered: bool  # True if the stock lasts until the course ends


@dataclass(frozen=True)
class StockAssessment:
    level: str  # "ok" | "low" | "out"
    refill_due: bool
    needs_alert: bool
    snoozed: bool
    needs_attention: bool


def estimate_runout(
    today: date,
    quantity: float,
    dose_amount: float,
    slots_per_day: int,
    repeat_days: Optional[Sequence[int]],
    todays_remaining_slots: int,
    course_end: Optional[date],
) -> RunoutEstimate:
    """Walk forward dose by dose until the stock can no longer cover a dose.

    `todays_remaining_slots` is how many of today's doses are still to be
    taken (doses already taken are already subtracted from `quantity`).
    """
    if dose_amount <= 0 or slots_per_day <= 0:
        return RunoutEstimate(None, None, False)

    remaining = quantity
    for offset in range(HORIZON_DAYS + 1):
        day = today + timedelta(days=offset)
        if course_end is not None and day > course_end:
            return RunoutEstimate(None, None, True)
        if not weekday_matches(day, repeat_days):
            continue
        doses_today = todays_remaining_slots if offset == 0 else slots_per_day
        for _ in range(doses_today):
            if remaining + _EPSILON >= dose_amount:
                remaining -= dose_amount
            else:
                return RunoutEstimate(day, offset, False)
    return RunoutEstimate(None, None, False)


def assess_stock(
    quantity: float,
    low_stock_threshold: float,
    remind_before_days: int,
    estimate: RunoutEstimate,
    snoozed_until: Optional[date],
    today: date,
) -> StockAssessment:
    if quantity <= 0:
        level = "out"
    elif quantity <= low_stock_threshold:
        level = "low"
    else:
        level = "ok"

    refill_due = (
        not estimate.course_covered
        and estimate.days_left is not None
        and estimate.days_left <= remind_before_days
    )
    # If the stock already lasts to the end of the course, nothing to warn about.
    needs_alert = (not estimate.course_covered) and (level != "ok" or refill_due)
    snoozed = snoozed_until is not None and today < snoozed_until
    return StockAssessment(
        level=level,
        refill_due=refill_due,
        needs_alert=needs_alert,
        snoozed=snoozed,
        needs_attention=needs_alert and not snoozed,
    )


def reminder_date(estimate: RunoutEstimate, remind_before_days: int) -> Optional[date]:
    """The day the refill reminder starts showing."""
    if estimate.runout_date is None:
        return None
    return estimate.runout_date - timedelta(days=remind_before_days)
