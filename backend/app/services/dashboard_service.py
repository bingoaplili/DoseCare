"""
Builds the data the Today dashboard needs in one response: today's doses,
medicine and refill counts, and a short recent-activity feed.
"""
from datetime import date
from typing import List

from sqlalchemy.orm import Session

from ..models.medication import DoseLog, Medicine, Prescription, StockMovement
from ..schemas.stock import ActivityView, DashboardToday, DoseView
from .brand_names import brand_changed, display_name, display_strength
from .medication_service import parse_repeat_days
from .pause_logic import is_paused_on, parse_ranges
from .schedule_logic import is_due_on
from .stock_service import active_medicines, default_unit, stock_views, taken_slots_by_medicine

_ACTIVITY_LIMIT = 5


def build_today(db: Session, user_id: int, today: date) -> DashboardToday:
    medicines = active_medicines(db, user_id, today)

    logs = db.query(DoseLog).filter(DoseLog.user_id == user_id, DoseLog.dose_date == today).all()
    log_by_key = {(log.medicine_id, log.slot): log for log in logs}

    doses: List[DoseView] = []
    for medicine in medicines:
        prescription = medicine.prescription
        repeat = parse_repeat_days(medicine.repeat_days) or None
        if not is_due_on(today, prescription.start_date, medicine.duration_days, repeat):
            continue
        if is_paused_on(today, parse_ranges(medicine.pause_ranges)):
            continue  # reminders paused
        unit = medicine.stock.unit if medicine.stock is not None else default_unit(medicine.form)
        for schedule in medicine.schedules:
            log = log_by_key.get((medicine.id, schedule.slot))
            doses.append(
                DoseView(
                    medicine_id=medicine.id,
                    medicine_name=display_name(medicine),
                    strength=display_strength(medicine),
                    prescribed_name=medicine.name,
                    prescribed_strength=medicine.strength,
                    generic_name=medicine.prescribed_generic_name,
                    brand_changed=brand_changed(medicine),
                    form=medicine.form,
                    dose_amount=medicine.dose_amount,
                    unit=unit,
                    slot=schedule.slot,
                    dose_time=schedule.dose_time.strftime("%H:%M"),
                    food_instruction=schedule.food_instruction,
                    taken=log is not None and log.status == "taken",
                    status=log.status if log is not None else "pending",
                    dose_log_id=log.id if log is not None else None,
                    taken_at=log.taken_at if log is not None else None,
                )
            )
    doses.sort(key=lambda d: (d.dose_time, d.medicine_name.lower()))

    taken_by_medicine = taken_slots_by_medicine(db, user_id, today)
    views = stock_views(medicines, taken_by_medicine, today)

    return DashboardToday(
        for_date=today,
        doses=doses,
        active_medicine_count=len(medicines),
        needs_attention_count=sum(1 for v in views if v.needs_attention),
        recent_activity=_recent_activity(db, user_id),
    )


def _recent_activity(db: Session, user_id: int) -> List[ActivityView]:
    items: List[ActivityView] = []

    dose_rows = (
        db.query(DoseLog, Medicine.name)
        .join(Medicine, DoseLog.medicine_id == Medicine.id)
        .filter(DoseLog.user_id == user_id)
        .order_by(DoseLog.taken_at.desc())
        .limit(_ACTIVITY_LIMIT)
        .all()
    )
    verbs = {"taken": "Took", "skipped": "Skipped", "missed": "Missed"}
    for log, name in dose_rows:
        verb = verbs.get(log.status, "Logged")
        items.append(ActivityView(kind="dose", title=f"{verb} {name} ({log.slot})", at=log.taken_at))

    prescriptions = (
        db.query(Prescription)
        .filter(Prescription.user_id == user_id)
        .order_by(Prescription.created_at.desc())
        .limit(_ACTIVITY_LIMIT)
        .all()
    )
    for rx in prescriptions:
        count = len(rx.medicines)
        noun = "medicine" if count == 1 else "medicines"
        verb = "Saved a draft prescription" if rx.status == "draft" else "Added a prescription"
        items.append(ActivityView(kind="prescription", title=f"{verb} with {count} {noun}", at=rx.created_at))

    movement_rows = (
        db.query(StockMovement, Medicine.name)
        .join(Medicine, StockMovement.medicine_id == Medicine.id)
        .filter(StockMovement.user_id == user_id, StockMovement.reason == "refill")
        .order_by(StockMovement.created_at.desc())
        .limit(_ACTIVITY_LIMIT)
        .all()
    )
    for movement, name in movement_rows:
        items.append(ActivityView(kind="stock", title=f"Restocked {name}", at=movement.created_at))

    items.sort(key=lambda a: a.at.timestamp() if a.at is not None else 0, reverse=True)
    return items[:_ACTIVITY_LIMIT]
