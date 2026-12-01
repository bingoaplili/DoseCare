"""
Business logic for Week 6: stock entry/update, refills, stock history,
refill-reminder snooze, and marking doses as taken (which deducts stock
automatically). The maths lives in stock_logic.py; this file talks to the
database and builds the responses.
"""
from datetime import date, timedelta
from typing import Dict, List, Optional, Set, Tuple

from sqlalchemy import func
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session, joinedload, selectinload

from ..models.medication import DoseLog, Medicine, MedicineStock, StockMovement
from ..schemas.adherence import DoseLogIn
from ..schemas.medication import StockIn
from ..schemas.stock import StockView, TakeDoseIn
from .brand_names import brand_changed, display_name, display_strength
from .errors import CareError
from .medication_service import parse_repeat_days
from .schedule_logic import course_end_date, is_due_on
from .stock_logic import RunoutEstimate, assess_stock, estimate_runout, reminder_date

_DEFAULT_UNITS = {
    "tablet": "tablets",
    "capsule": "capsules",
    "liquid": "ml",
    "topical": "units",
    "other": "units",
}


def default_unit(form: str) -> str:
    return _DEFAULT_UNITS.get(form, "units")


def _medicine_query(db: Session):
    return db.query(Medicine).options(
        selectinload(Medicine.schedules),
        joinedload(Medicine.stock),
        joinedload(Medicine.prescription),
    )


def owned_medicine(db: Session, user_id: int, medicine_id: int) -> Medicine:
    medicine = _medicine_query(db).filter(Medicine.id == medicine_id, Medicine.user_id == user_id).first()
    if medicine is None:
        raise CareError("Medicine not found.", 404)
    return medicine


def active_medicines(db: Session, user_id: int, today: date) -> List[Medicine]:
    """Medicines in active prescriptions whose course has not finished."""
    rows = (
        _medicine_query(db)
        .filter(Medicine.user_id == user_id, Medicine.prescription.has(status="active"))
        .order_by(Medicine.name)
        .all()
    )
    result = []
    for medicine in rows:
        end = course_end_date(medicine.prescription.start_date, medicine.duration_days)
        if end is None or end >= today:
            result.append(medicine)
    return result


def taken_slots_by_medicine(db: Session, user_id: int, day: date) -> Dict[int, Set[str]]:
    """Slots already dealt with today (taken, skipped or missed). They are no
    longer "still to come", which is what the run-out prediction needs."""
    logs = db.query(DoseLog).filter(DoseLog.user_id == user_id, DoseLog.dose_date == day).all()
    result: Dict[int, Set[str]] = {}
    for log in logs:
        result.setdefault(log.medicine_id, set()).add(log.slot)
    return result


def build_stock_view(medicine: Medicine, today: date, taken_slots: Set[str]) -> StockView:
    slots = [s.slot for s in medicine.schedules]
    per_day = len(slots)
    stock = medicine.stock
    base = dict(
        medicine_id=medicine.id,
        medicine_name=display_name(medicine),
        strength=display_strength(medicine),
        form=medicine.form,
        dose_amount=medicine.dose_amount,
        doses_per_day=per_day,
        prescribed_name=medicine.name,
        prescribed_strength=medicine.strength,
        generic_name=medicine.prescribed_generic_name,
        brand_changed=brand_changed(medicine),
    )
    if stock is None:
        return StockView(has_stock=False, level="no_stock", **base)

    start = medicine.prescription.start_date
    end = course_end_date(start, medicine.duration_days)
    repeat = parse_repeat_days(medicine.repeat_days) or None

    # If the course has not started yet, predict from the start date.
    estimate_from = max(today, start)
    if estimate_from == today:
        remaining_today = per_day - len(taken_slots & set(slots))
    else:
        remaining_today = per_day
    estimate = estimate_runout(
        estimate_from,
        stock.current_quantity,
        medicine.dose_amount,
        per_day,
        repeat,
        remaining_today,
        end,
    )
    if estimate.runout_date is not None:
        # Always report "days left" counted from today, not from the start date.
        estimate = RunoutEstimate(
            estimate.runout_date,
            (estimate.runout_date - today).days,
            estimate.course_covered,
        )
    assessment = assess_stock(
        stock.current_quantity,
        stock.low_stock_threshold,
        stock.remind_before_days,
        estimate,
        stock.snoozed_until,
        today,
    )
    return StockView(
        has_stock=True,
        quantity=stock.current_quantity,
        unit=stock.unit,
        low_stock_threshold=stock.low_stock_threshold,
        remind_before_days=stock.remind_before_days,
        expiry_date=stock.expiry_date,
        level=assessment.level,
        refill_due=assessment.refill_due,
        needs_attention=assessment.needs_attention,
        snoozed=assessment.snoozed,
        snoozed_until=stock.snoozed_until,
        estimated_runout_date=estimate.runout_date,
        days_left=estimate.days_left,
        refill_reminder_date=reminder_date(estimate, stock.remind_before_days),
        course_covered=estimate.course_covered,
        **base,
    )


def stock_views(
    medicines: List[Medicine], taken_by_medicine: Dict[int, Set[str]], today: date
) -> List[StockView]:
    views = [build_stock_view(m, today, taken_by_medicine.get(m.id, set())) for m in medicines]
    # Medicines that need attention first, then alphabetical.
    views.sort(key=lambda v: (not v.needs_attention, v.medicine_name.lower()))
    return views


def list_stock_views(db: Session, user_id: int, today: date) -> List[StockView]:
    medicines = active_medicines(db, user_id, today)
    return stock_views(medicines, taken_slots_by_medicine(db, user_id, today), today)


def _view_for(db: Session, user_id: int, medicine_id: int, today: date) -> StockView:
    medicine = owned_medicine(db, user_id, medicine_id)
    taken = taken_slots_by_medicine(db, user_id, today).get(medicine.id, set())
    return build_stock_view(medicine, today, taken)


# ---------- Stock entry, update, refill, snooze, history ----------

def set_stock(db: Session, user_id: int, medicine_id: int, data: StockIn, today: date) -> StockView:
    medicine = owned_medicine(db, user_id, medicine_id)
    stock = medicine.stock
    if stock is None:
        db.add(
            MedicineStock(
                user_id=user_id,
                medicine_id=medicine.id,
                current_quantity=data.quantity,
                unit=data.unit,
                low_stock_threshold=data.low_stock_threshold,
                remind_before_days=data.remind_before_days,
                expiry_date=data.expiry_date,
            )
        )
        db.add(
            StockMovement(
                user_id=user_id,
                medicine_id=medicine.id,
                change=data.quantity,
                quantity_after=data.quantity,
                reason="initial",
            )
        )
    else:
        delta = round(data.quantity - stock.current_quantity, 6)
        if delta != 0:
            db.add(
                StockMovement(
                    user_id=user_id,
                    medicine_id=medicine.id,
                    change=delta,
                    quantity_after=data.quantity,
                    reason="adjustment",
                )
            )
        stock.current_quantity = data.quantity
        stock.unit = data.unit
        stock.low_stock_threshold = data.low_stock_threshold
        stock.remind_before_days = data.remind_before_days
        stock.expiry_date = data.expiry_date
    db.commit()
    return _view_for(db, user_id, medicine_id, today)


def _require_stock(medicine: Medicine) -> MedicineStock:
    if medicine.stock is None:
        raise CareError("Set up stock for this medicine first.", 409)
    return medicine.stock


def refill_stock(
    db: Session, user_id: int, medicine_id: int, quantity: float, note: Optional[str], today: date
) -> StockView:
    medicine = owned_medicine(db, user_id, medicine_id)
    stock = _require_stock(medicine)
    stock.current_quantity = round(stock.current_quantity + quantity, 6)
    stock.snoozed_until = None  # a refill ends any snooze
    db.add(
        StockMovement(
            user_id=user_id,
            medicine_id=medicine.id,
            change=quantity,
            quantity_after=stock.current_quantity,
            reason="refill",
            note=(note or "").strip() or None,
        )
    )
    db.commit()
    return _view_for(db, user_id, medicine_id, today)


def snooze_reminder(db: Session, user_id: int, medicine_id: int, days: int, today: date) -> StockView:
    medicine = owned_medicine(db, user_id, medicine_id)
    stock = _require_stock(medicine)
    stock.snoozed_until = today + timedelta(days=days)
    db.commit()
    return _view_for(db, user_id, medicine_id, today)


def stock_history(db: Session, user_id: int, medicine_id: int, limit: int) -> List[StockMovement]:
    owned_medicine(db, user_id, medicine_id)  # 404 if it isn't theirs
    return (
        db.query(StockMovement)
        .filter(StockMovement.user_id == user_id, StockMovement.medicine_id == medicine_id)
        .order_by(StockMovement.id.desc())
        .limit(limit)
        .all()
    )


# ---------- Doses: mark taken (auto-deducts stock) and undo ----------

def set_dose_status(
    db: Session, user_id: int, data: DoseLogIn, today: date
) -> Tuple[int, str, Optional[StockView]]:
    """Record a dose as taken, skipped or missed (Week 9).

    One row per (medicine, slot, date) - the database enforces this - so a
    dose can never be logged twice. Changing the status updates that row.
    Stock changes only when a dose becomes taken (deduct once) or stops being
    taken (give the same amount back), so it can never be deducted twice.
    """
    medicine = owned_medicine(db, user_id, data.medicine_id)
    prescription = medicine.prescription
    if prescription.status != "active":
        raise CareError("This prescription is not active.", 400)

    dose_date = data.dose_date or today
    if dose_date > today + timedelta(days=1):
        raise CareError("You can't record a dose in the future.", 400)
    if data.status != "taken" and dose_date > today:
        raise CareError("You can only skip or mark a dose as missed once its day has begun.", 400)
    if data.slot not in [s.slot for s in medicine.schedules]:
        raise CareError("This medicine has no dose in that part of the day.", 400)
    repeat = parse_repeat_days(medicine.repeat_days) or None
    if not is_due_on(dose_date, prescription.start_date, medicine.duration_days, repeat):
        raise CareError("This medicine isn't scheduled on that day.", 400)

    log = (
        db.query(DoseLog)
        .filter(
            DoseLog.medicine_id == medicine.id,
            DoseLog.slot == data.slot,
            DoseLog.dose_date == dose_date,
        )
        .first()
    )
    if log is not None and log.status == data.status:
        raise CareError(f"This dose is already marked as {data.status}.", 409)

    was_taken = log is not None and log.status == "taken"
    now_taken = data.status == "taken"
    stock = medicine.stock

    if log is None:
        log = DoseLog(
            user_id=user_id,
            medicine_id=medicine.id,
            slot=data.slot,
            dose_date=dose_date,
            status=data.status,
            amount_deducted=0,
        )
        db.add(log)
    else:
        log.status = data.status
        log.taken_at = func.now()  # the moment the user last changed this dose

    if now_taken and not was_taken and stock is not None:
        new_quantity = max(0.0, round(stock.current_quantity - medicine.dose_amount, 6))
        deducted = round(stock.current_quantity - new_quantity, 6)
        stock.current_quantity = new_quantity
        log.amount_deducted = deducted
        if deducted > 0:
            db.add(
                StockMovement(
                    user_id=user_id,
                    medicine_id=medicine.id,
                    change=-deducted,
                    quantity_after=new_quantity,
                    reason="dose",
                    note=f"{data.slot.capitalize()} dose",
                )
            )
    elif was_taken and not now_taken:
        if stock is not None and log.amount_deducted > 0:
            stock.current_quantity = round(stock.current_quantity + log.amount_deducted, 6)
            db.add(
                StockMovement(
                    user_id=user_id,
                    medicine_id=medicine.id,
                    change=log.amount_deducted,
                    quantity_after=stock.current_quantity,
                    reason="dose_undo",
                    note=f"Dose changed to {data.status}",
                )
            )
        log.amount_deducted = 0

    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise CareError(f"This dose is already marked as {data.status}.", 409)
    db.refresh(log)
    view = _view_for(db, user_id, medicine.id, today) if stock is not None else None
    return log.id, log.status, view


def take_dose(db: Session, user_id: int, data: TakeDoseIn, today: date) -> Tuple[int, Optional[StockView]]:
    """Week 6 endpoint: mark a dose as taken (kept so the app keeps working)."""
    log_id, _status, view = set_dose_status(
        db,
        user_id,
        DoseLogIn(medicine_id=data.medicine_id, slot=data.slot, dose_date=data.dose_date, status="taken"),
        today,
    )
    return log_id, view


def undo_dose(db: Session, user_id: int, dose_log_id: int, today: date) -> Optional[StockView]:
    log = db.query(DoseLog).filter(DoseLog.id == dose_log_id, DoseLog.user_id == user_id).first()
    if log is None:
        raise CareError("That dose record could not be found.", 404)
    medicine = owned_medicine(db, user_id, log.medicine_id)
    stock = medicine.stock
    if stock is not None and log.amount_deducted > 0:
        stock.current_quantity = round(stock.current_quantity + log.amount_deducted, 6)
        db.add(
            StockMovement(
                user_id=user_id,
                medicine_id=medicine.id,
                change=log.amount_deducted,
                quantity_after=stock.current_quantity,
                reason="dose_undo",
                note="Dose unmarked",
            )
        )
    medicine_id = medicine.id
    had_stock = stock is not None
    db.delete(log)
    db.commit()
    return _view_for(db, user_id, medicine_id, today) if had_stock else None
