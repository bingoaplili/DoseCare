"""
Which brand name was ACTIVE on a given day (pure functions, no database).

The prescribed name (Medicine.name) is never changed. The brand the patient
actually takes is recorded as events ('purchased' / 'changed') in
medicine_brand_history. For a past dose we show the brand that had been
recorded as active by that date, so changing brand later does not relabel
earlier adherence history.
"""
from datetime import date
from typing import Iterable, Optional, Tuple

# (event, brand_name, day the event was recorded)
BrandEventTuple = Tuple[str, str, date]

_ACTIVATING = ("purchased", "changed")


def active_name_on(prescribed_name: str, events: Iterable[BrandEventTuple], day: date) -> str:
    """Name of the active medicine on `day`: the most recently recorded purchased
    brand on or before that day, otherwise the prescribed name."""
    chosen: Optional[Tuple[date, str]] = None
    for event, brand_name, recorded in events:
        if event not in _ACTIVATING or not brand_name or recorded > day:
            continue
        if chosen is None or recorded >= chosen[0]:  # later (or same-day, later in the list) wins
            chosen = (recorded, brand_name)
    return chosen[1] if chosen else prescribed_name
