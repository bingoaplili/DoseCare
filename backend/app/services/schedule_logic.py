"""
Pure schedule rules for Week 5 (no database, no FastAPI).

Turns a simple choice such as "twice daily, after food" into concrete
Morning / Afternoon / Night dose slots, and answers "is this medicine due on
this day?". Kept free of third-party imports so it is easy to unit test.
"""
from dataclasses import dataclass
from datetime import date, time, timedelta
from typing import Dict, List, Optional, Sequence

# morning/afternoon/night keep their old meaning. extra1-3 are free "custom time" doses that can be
# set to any time of day (used for four times daily and for custom schedules).
SLOTS = ("morning", "afternoon", "night", "extra1", "extra2", "extra3")

# Each slot accepts a custom time, but only inside its own part of the day.
SLOT_WINDOWS = {
    "morning": (time(4, 0), time(11, 59)),
    "afternoon": (time(12, 0), time(17, 59)),
    "night": (time(18, 0), time(23, 59)),
    "extra1": (time(0, 0), time(23, 59)),
    "extra2": (time(0, 0), time(23, 59)),
    "extra3": (time(0, 0), time(23, 59)),
}

DEFAULT_TIMES = {
    "morning": time(8, 0),
    "afternoon": time(14, 0),
    "night": time(21, 0),
    "extra1": time(17, 0),
    "extra2": time(12, 0),
    "extra3": time(22, 30),
}
# "Four times daily" spreads the doses through the day.
FREQUENCY_DEFAULT_TIMES = {
    "four_times_daily": {"morning": time(8, 0), "afternoon": time(13, 0), "extra1": time(17, 0), "night": time(21, 0)},
}

FREQUENCY_SLOTS = {
    "once_daily": ("morning",),
    "twice_daily": ("morning", "night"),
    "three_times_daily": ("morning", "afternoon", "night"),
    "four_times_daily": ("morning", "afternoon", "extra1", "night"),
}

FOOD_INSTRUCTIONS = ("before_food", "after_food", "with_food", "any")


class ScheduleError(ValueError):
    """Raised when a schedule request is invalid. The message is user-facing."""


@dataclass(frozen=True)
class SlotPlan:
    slot: str
    dose_time: time
    food_instruction: str


def parse_hhmm(text: str) -> time:
    try:
        hours_text, minutes_text = text.strip().split(":")
        hours, minutes = int(hours_text), int(minutes_text)
        return time(hours, minutes)
    except (ValueError, AttributeError):
        raise ScheduleError("Please enter times as HH:MM, for example 08:30.")


def generate_schedule(
    frequency: str,
    custom_slots: Optional[Sequence[str]] = None,
    times: Optional[Dict[str, str]] = None,
    food_instruction: str = "any",
) -> List[SlotPlan]:
    """Build the list of dose slots for one medicine.

    * Presets (once/twice/three times daily) pick the slots automatically.
    * "custom" uses exactly the slots given in `custom_slots`.
    * `times` can override the default time of any chosen slot.
    """
    if food_instruction not in FOOD_INSTRUCTIONS:
        raise ScheduleError("Please choose a valid food instruction.")

    if frequency == "custom":
        chosen = list(dict.fromkeys(custom_slots or []))  # unique, keeps order
        if not chosen:
            raise ScheduleError("Choose at least one time of day.")
        for slot in chosen:
            if slot not in SLOTS:
                raise ScheduleError("Please choose valid dose times.")
    elif frequency in FREQUENCY_SLOTS:
        chosen = list(FREQUENCY_SLOTS[frequency])
    else:
        raise ScheduleError("Please choose how often the medicine is taken.")

    # Always return slots in day order, regardless of the order received.
    chosen.sort(key=SLOTS.index)

    overrides = times or {}
    for slot in overrides:
        if slot not in chosen:
            raise ScheduleError("A time was given for a period that is not selected.")

    plans: List[SlotPlan] = []
    for slot in chosen:
        default = FREQUENCY_DEFAULT_TIMES.get(frequency, {}).get(slot, DEFAULT_TIMES[slot])
        dose_time = parse_hhmm(overrides[slot]) if slot in overrides else default
        start, end = SLOT_WINDOWS[slot]
        if not (start <= dose_time <= end):
            raise ScheduleError(
                f"The {slot} time must be between {start.strftime('%H:%M')} "
                f"and {end.strftime('%H:%M')}."
            )
        plans.append(SlotPlan(slot, dose_time, food_instruction))
    if len({p.dose_time for p in plans}) != len(plans):
        raise ScheduleError("Two doses are set for the same time. Please use different times.")
    plans.sort(key=lambda p: p.dose_time)  # earliest dose first
    return plans


def normalize_repeat_days(days: Optional[Sequence[int]]) -> Optional[List[int]]:
    """Weekdays use Monday=0 ... Sunday=6. None means every day."""
    if not days:
        return None
    unique = sorted(set(days))
    for d in unique:
        if d < 0 or d > 6:
            raise ScheduleError("Repeat days must be between Monday and Sunday.")
    return None if len(unique) == 7 else unique


def course_end_date(start_date: date, duration_days: Optional[int]) -> Optional[date]:
    """Last day of the course (inclusive). None means ongoing."""
    if duration_days is None:
        return None
    return start_date + timedelta(days=duration_days - 1)


def weekday_matches(day: date, repeat_days: Optional[Sequence[int]]) -> bool:
    return repeat_days is None or day.weekday() in repeat_days


def is_due_on(
    day: date,
    start_date: date,
    duration_days: Optional[int],
    repeat_days: Optional[Sequence[int]],
) -> bool:
    """True if the medicine has doses on `day`."""
    if day < start_date:
        return False
    end = course_end_date(start_date, duration_days)
    if end is not None and day > end:
        return False
    return weekday_matches(day, repeat_days)
