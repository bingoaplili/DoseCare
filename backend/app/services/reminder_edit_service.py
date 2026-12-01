"""Pause, resume and re-time a medicine's reminders. Recorded doses are never changed or removed."""
from datetime import date

from sqlalchemy.orm import Session

from ..schemas.medication import MedicineOut, ReminderTimesIn
from . import pause_logic, stock_service
from .errors import CareError
from .medication_service import medicine_out
from .schedule_logic import SLOT_WINDOWS, ScheduleError, parse_hhmm


def _result(db: Session, user_id: int, medicine_id: int) -> MedicineOut:
    medicine = stock_service.owned_medicine(db, user_id, medicine_id)
    return medicine_out(medicine, medicine.prescription)


def pause(db: Session, user_id: int, medicine_id: int, today: date) -> MedicineOut:
    medicine = stock_service.owned_medicine(db, user_id, medicine_id)
    ranges = pause_logic.parse_ranges(medicine.pause_ranges)
    medicine.pause_ranges = pause_logic.serialize_ranges(pause_logic.pause(ranges, today))
    db.commit()
    return _result(db, user_id, medicine_id)


def resume(db: Session, user_id: int, medicine_id: int, today: date) -> MedicineOut:
    medicine = stock_service.owned_medicine(db, user_id, medicine_id)
    ranges = pause_logic.parse_ranges(medicine.pause_ranges)
    medicine.pause_ranges = pause_logic.serialize_ranges(pause_logic.resume(ranges, today)) or None
    db.commit()
    return _result(db, user_id, medicine_id)


def set_times(db: Session, user_id: int, medicine_id: int, data: ReminderTimesIn) -> MedicineOut:
    """Changes the clock time of doses the medicine already has. The number of doses and the days
    stay as they are, so adherence history keeps its meaning."""
    medicine = stock_service.owned_medicine(db, user_id, medicine_id)
    by_slot = {s.slot: s for s in medicine.schedules}
    new_times = {s.slot: s.dose_time for s in medicine.schedules}
    for slot, text in data.times.items():
        if slot not in by_slot:
            raise CareError("That medicine has no dose at that time of day.", 400)
        try:
            value = parse_hhmm(text)
        except ScheduleError as error:
            raise CareError(str(error), 400)
        start, end = SLOT_WINDOWS[slot]
        if not (start <= value <= end):
            raise CareError(f"The {slot} time must be between {start.strftime('%H:%M')} and {end.strftime('%H:%M')}.", 400)
        new_times[slot] = value
    if len(set(new_times.values())) != len(new_times):
        raise CareError("Two doses are set for the same time. Please use different times.", 400)
    for slot, value in new_times.items():
        by_slot[slot].dose_time = value
    db.commit()
    return _result(db, user_id, medicine_id)
