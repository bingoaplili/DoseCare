"""
The single source of truth for WHAT the phone should notify and WHEN (pure, no database).

The Flutter app asks the backend for this plan and schedules exactly these local
notifications. Because the text is built here, every notification uses the ACTIVE
medicine name: the purchased brand if the patient entered one, otherwise the
prescribed name. The prescribed name only appears in `prescribed_name`, for reference.

Each notification has a deterministic id, so re-scheduling the same plan replaces
notifications instead of duplicating them, and cancelled/edited medicines can be
cleared by id.
"""
import zlib
from dataclasses import dataclass
from datetime import date, datetime, time, timedelta
from typing import Dict, List, Optional, Sequence

from .pause_logic import PauseRange, is_paused_on
from .schedule_logic import is_due_on

KIND_ADVANCE = "advance"  # one hour before
KIND_MAIN = "main"  # at the scheduled time
ADVANCE_MINUTES = 60
DEFAULT_HORIZON_DAYS = 7
DEFAULT_MAX_ITEMS = 60  # iOS keeps at most 64 pending local notifications


@dataclass(frozen=True)
class PlanMedicine:
    medicine_id: int
    active_name: str  # purchased brand, or the prescribed name when none was entered
    active_strength: Optional[str]
    prescribed_name: str
    dose_amount: float
    form: str
    start_date: date
    duration_days: Optional[int]
    repeat_days: Optional[Sequence[int]]
    slot_times: Dict[str, str]  # {"morning": "08:00"}
    food_instruction: Dict[str, str]  # {"morning": "after_food"}
    prescription_status: str  # only "active" produces notifications
    prescription_id: Optional[int] = None  # lets a notification tap open the right screen
    paused: Sequence[PauseRange] = ()


@dataclass(frozen=True)
class PlannedNotification:
    id: int
    kind: str
    medicine_id: int
    slot: str
    dose_date: date
    fire_at: datetime  # device-local wall-clock time
    title: str
    body: str
    active_name: str
    active_strength: Optional[str]
    food_instruction: str
    prescribed_name: str
    prescription_id: Optional[int] = None


def label(name: str, strength: Optional[str]) -> str:
    """'Ace' + '500 mg' -> 'Ace 500 mg' (no repeat if the strength is already in the name)."""
    if strength and strength.strip().lower() not in name.lower():
        return f"{name} {strength.strip()}"
    return name


def notification_id(medicine_id: int, slot: str, day: date, kind: str) -> int:
    """Stable 31-bit id (Android/iOS need a 32-bit int)."""
    return zlib.crc32(f"{medicine_id}|{slot}|{day.isoformat()}|{kind}".encode()) & 0x7FFFFFFF


def _format_dose(amount: float, form: str) -> str:
    number = f"{amount:g}"
    return f"{number} {form}" if form else number


def build_plan(
    medicines: Sequence[PlanMedicine],
    now: datetime,
    horizon_days: int = DEFAULT_HORIZON_DAYS,
    max_items: int = DEFAULT_MAX_ITEMS,
) -> List[PlannedNotification]:
    items: List[PlannedNotification] = []
    for med in medicines:
        if med.prescription_status != "active":
            continue  # drafts are unconfirmed; completed courses are over
        shown = label(med.active_name, med.active_strength)
        for offset in range(horizon_days + 1):
            day = now.date() + timedelta(days=offset)
            if not is_due_on(day, med.start_date, med.duration_days, med.repeat_days):
                continue
            if is_paused_on(day, med.paused):
                continue  # paused reminders produce no notifications
            for slot, hhmm in med.slot_times.items():
                hours, minutes = (int(x) for x in hhmm.split(":"))
                main_at = datetime.combine(day, time(hours, minutes))
                for kind, fire_at in (
                    (KIND_ADVANCE, main_at - timedelta(minutes=ADVANCE_MINUTES)),
                    (KIND_MAIN, main_at),
                ):
                    if fire_at <= now:
                        continue
                    if kind == KIND_ADVANCE:
                        title = f"{shown} reminder"
                        body = f"Your {shown} reminder is coming up in one hour."
                    else:
                        title = f"Time to take your {shown}"
                        body = f"Time to take your {shown}. Dose: {_format_dose(med.dose_amount, med.form)}."
                        food = med.food_instruction.get(slot, "any")
                        if food != "any":
                            body += f" ({food.replace('_', ' ')})"
                    items.append(
                        PlannedNotification(
                            id=notification_id(med.medicine_id, slot, day, kind),
                            kind=kind,
                            medicine_id=med.medicine_id,
                            slot=slot,
                            dose_date=day,
                            fire_at=fire_at,
                            title=title,
                            body=body,
                            active_name=shown,
                            active_strength=med.active_strength,
                            food_instruction=med.food_instruction.get(slot, "any"),
                            prescribed_name=med.prescribed_name,
                            prescription_id=med.prescription_id,
                        )
                    )
    items.sort(key=lambda n: (n.fire_at, n.id))
    return items[:max_items]
