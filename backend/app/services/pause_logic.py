"""
Pausing and resuming a medicine's reminders (pure functions, no database).

A pause is a range of days [start, end] (end None = still paused). On paused days no dose is
scheduled, notified or counted as missed. Doses that were already RECORDED on those days stay
in the history. Nothing recorded is ever changed or removed by pausing.
"""
from datetime import date
from typing import List, Optional, Sequence, Tuple

PauseRange = Tuple[date, Optional[date]]


def parse_ranges(raw: Optional[Sequence]) -> List[PauseRange]:
    """From the stored JSON, e.g. [["2026-11-20", "2026-11-23"], ["2026-11-28", null]]."""
    ranges: List[PauseRange] = []
    for item in raw or []:
        try:
            start = date.fromisoformat(item[0])
            end = date.fromisoformat(item[1]) if item[1] else None
        except (TypeError, ValueError, IndexError):
            continue
        ranges.append((start, end))
    return ranges


def serialize_ranges(ranges: Sequence[PauseRange]) -> List[list]:
    return [[s.isoformat(), e.isoformat() if e else None] for s, e in ranges]


def is_paused_on(day: date, ranges: Sequence[PauseRange]) -> bool:
    return any(start <= day and (end is None or day <= end) for start, end in ranges)


def paused_since(ranges: Sequence[PauseRange]) -> Optional[date]:
    """Start of the open (not yet resumed) pause, if any."""
    for start, end in ranges:
        if end is None:
            return start
    return None


def pause(ranges: Sequence[PauseRange], today: date) -> List[PauseRange]:
    if paused_since(ranges) is not None:
        return list(ranges)  # already paused
    return list(ranges) + [(today, None)]


def resume(ranges: Sequence[PauseRange], today: date) -> List[PauseRange]:
    """Doses are due again from `today`. A pause that began today and ends today disappears."""
    result: List[PauseRange] = []
    for start, end in ranges:
        if end is None:
            if start < today:
                result.append((start, date.fromordinal(today.toordinal() - 1)))
            continue  # started today (or later): nothing was ever paused
        result.append((start, end))
    return result
