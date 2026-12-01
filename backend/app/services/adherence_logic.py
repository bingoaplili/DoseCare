"""
Pure adherence rules for Weeks 9-10 (no database, no FastAPI).

How a dose is counted
---------------------
For every medicine in a non-draft prescription, every day the medicine is
due, and every Morning/Afternoon/Night slot it has, there is one scheduled
dose:

* a logged dose counts with the status the user chose (taken / skipped /
  missed);
* an unlogged dose on a PAST day counts as missed ("auto-missed") - but only
  for active prescriptions, and only for days after the prescription was
  added to the app, so back-dated prescriptions are not punished;
* an unlogged dose today is still pending and is not counted yet.

Adherence % = taken / scheduled. Skipped and missed doses both lower it.
"""
from dataclasses import dataclass, field
from datetime import date, timedelta
from typing import Dict, Iterable, List, Optional, Sequence, Tuple

from .pause_logic import PauseRange, is_paused_on
from .schedule_logic import course_end_date, is_due_on

TAKEN, SKIPPED, MISSED = "taken", "skipped", "missed"
STATUSES = (TAKEN, SKIPPED, MISSED)


@dataclass(frozen=True)
class MedPlan:
    medicine_id: int
    name: str
    start_date: date
    duration_days: Optional[int]
    repeat_days: Optional[Sequence[int]]
    slot_times: Dict[str, str]  # {"morning": "08:00"}
    auto_missed_from: Optional[date] = None  # None = never auto-miss (e.g. completed)
    paused: Sequence[PauseRange] = ()  # days with reminders paused


@dataclass(frozen=True)
class LogInfo:
    status: str
    log_id: Optional[int] = None
    acted_at: Optional[object] = None


@dataclass(frozen=True)
class DoseEntry:
    medicine_id: int
    name: str
    slot: str
    dose_date: date
    dose_time: str
    status: str
    logged: bool
    log_id: Optional[int] = None
    acted_at: Optional[object] = None


@dataclass
class Counts:
    taken: int = 0
    skipped: int = 0
    missed: int = 0

    @property
    def scheduled(self) -> int:
        return self.taken + self.skipped + self.missed

    @property
    def percent(self) -> Optional[float]:
        """None (not 0) when nothing was scheduled, so the UI never invents a figure."""
        if self.scheduled == 0:
            return None
        return round(self.taken * 100 / self.scheduled, 1)

    def add(self, status: str) -> None:
        if status == TAKEN:
            self.taken += 1
        elif status == SKIPPED:
            self.skipped += 1
        else:
            self.missed += 1


SlotKey = Tuple[int, str, date]


def expand_doses(
    plans: Iterable[MedPlan],
    logs: Dict[SlotKey, LogInfo],
    start: date,
    end: date,
    today: date,
) -> List[DoseEntry]:
    """Every counted dose with start <= day <= min(end, today)."""
    last_day = min(end, today)
    entries: List[DoseEntry] = []
    for plan in plans:
        first = max(start, plan.start_date)
        course_end = course_end_date(plan.start_date, plan.duration_days)
        final = min(last_day, course_end) if course_end is not None else last_day
        day = first
        while day <= final:
            if is_due_on(day, plan.start_date, plan.duration_days, plan.repeat_days):
                paused_today = is_paused_on(day, plan.paused)
                for slot, dose_time in plan.slot_times.items():
                    log = logs.get((plan.medicine_id, slot, day))
                    if log is None and paused_today:
                        continue  # paused: nothing scheduled, so nothing can be missed
                    if log is not None:
                        entries.append(
                            DoseEntry(plan.medicine_id, plan.name, slot, day, dose_time,
                                      log.status, True, log.log_id, log.acted_at)
                        )
                    elif (
                        plan.auto_missed_from is not None
                        and day >= plan.auto_missed_from
                        and day < today
                    ):
                        entries.append(
                            DoseEntry(plan.medicine_id, plan.name, slot, day, dose_time, MISSED, False)
                        )
            day += timedelta(days=1)
    return entries


def tally(entries: Iterable[DoseEntry]) -> Counts:
    counts = Counts()
    for entry in entries:
        counts.add(entry.status)
    return counts


def group_by_day(entries: Iterable[DoseEntry]) -> Dict[date, Counts]:
    result: Dict[date, Counts] = {}
    for entry in entries:
        result.setdefault(entry.dose_date, Counts()).add(entry.status)
    return result


def week_start(day: date) -> date:
    """Monday of the week containing `day`."""
    return day - timedelta(days=day.weekday())


def group_by_week(entries: Iterable[DoseEntry]) -> Dict[date, Counts]:
    result: Dict[date, Counts] = {}
    for entry in entries:
        result.setdefault(week_start(entry.dose_date), Counts()).add(entry.status)
    return result


def group_by_month(entries: Iterable[DoseEntry]) -> Dict[date, Counts]:
    result: Dict[date, Counts] = {}
    for entry in entries:
        key = entry.dose_date.replace(day=1)
        result.setdefault(key, Counts()).add(entry.status)
    return result


def group_by_medicine(entries: Iterable[DoseEntry]) -> Dict[Tuple[int, str], Counts]:
    result: Dict[Tuple[int, str], Counts] = {}
    for entry in entries:
        result.setdefault((entry.medicine_id, entry.name), Counts()).add(entry.status)
    return result


def months_back(today: date, count: int) -> List[date]:
    """First day of each of the last `count` months, oldest first."""
    year, month = today.year, today.month
    months: List[date] = []
    for _ in range(count):
        months.append(date(year, month, 1))
        month -= 1
        if month == 0:
            month, year = 12, year - 1
    return list(reversed(months))


def current_streak(per_day: Dict[date, Counts], today: date) -> int:
    """Consecutive days (ending yesterday, or today if today has doses
    logged) on which every counted dose was taken."""
    streak = 0
    day = today
    today_counts = per_day.get(today)
    if today_counts is None or today_counts.scheduled == 0:
        day = today - timedelta(days=1)
    while True:
        counts = per_day.get(day)
        if counts is None or counts.scheduled == 0:
            # A day with no scheduled doses neither extends nor breaks a streak.
            if day < today - timedelta(days=400):
                break
            if counts is None:
                # No data at all for this day: stop once we run out of history.
                if not per_day or day < min(per_day):
                    break
                day -= timedelta(days=1)
                continue
        if counts.missed or counts.skipped:
            break
        streak += 1
        day -= timedelta(days=1)
    return streak
