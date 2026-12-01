"""
Business logic for medical fields, doctors, prescriptions, medicines and
their auto-generated schedules (Week 5). Routes stay thin and call here.
"""
from datetime import date, timedelta
from typing import List, Optional

from sqlalchemy import func, or_
from sqlalchemy.orm import Session, joinedload, selectinload

from ..models.medication import (
    Doctor,
    MedicalField,
    Medicine,
    MedicineSchedule,
    MedicineStock,
    Prescription,
    StockMovement,
)
from ..schemas.medication import (
    DoctorCreate,
    FieldCreate,
    MedicineOut,
    PrescriptionCreate,
    PrescriptionOut,
    PrescriptionUpdate,
    ScheduleOut,
)
from ..schemas.records import FieldUpdate
from . import brand_service
from .brand_names import brand_changed, display_name
from .errors import CareError
from .pause_logic import parse_ranges, paused_since
from .schedule_logic import course_end_date, generate_schedule

_ALLOWED_STATUS_CHANGES = {
    "draft": {"active"},
    "active": {"completed"},
    "completed": {"active"},
}


def _clean(text: Optional[str]) -> Optional[str]:
    if text is None:
        return None
    text = text.strip()
    return text or None


def parse_repeat_days(value: Optional[str]) -> List[int]:
    if not value:
        return []
    return [int(part) for part in value.split(",") if part != ""]


# ---------- Medical fields and doctors ----------

def list_fields(db: Session, user_id: int) -> List[MedicalField]:
    return (
        db.query(MedicalField)
        .filter(MedicalField.user_id == user_id)
        .order_by(func.lower(MedicalField.name))
        .all()
    )


def create_field(db: Session, user_id: int, data: FieldCreate) -> MedicalField:
    existing = (
        db.query(MedicalField)
        .filter(MedicalField.user_id == user_id, func.lower(MedicalField.name) == data.name.lower())
        .first()
    )
    if existing is not None:
        raise CareError("A medical field with this name already exists.", 409)
    field = MedicalField(user_id=user_id, name=data.name, description=_clean(data.description))
    db.add(field)
    db.commit()
    db.refresh(field)
    return field


def _owned_field(db: Session, user_id: int, field_id: int) -> MedicalField:
    field = db.query(MedicalField).filter(MedicalField.id == field_id, MedicalField.user_id == user_id).first()
    if field is None:
        raise CareError("The selected medical field could not be found.", 404)
    return field


def list_doctors(db: Session, user_id: int) -> List[Doctor]:
    return db.query(Doctor).filter(Doctor.user_id == user_id).order_by(func.lower(Doctor.name)).all()


def _doctor_values(data: DoctorCreate) -> dict:
    return dict(
        name=data.name,
        field_id=data.field_id,
        hospital=_clean(data.hospital),
        specialization=_clean(data.specialization),
        phone=_clean(data.phone),
        email=_clean(data.email),
        address=_clean(data.address),
        notes=_clean(data.notes),
    )


def _check_doctor_name_free(db: Session, user_id: int, name: str, ignore_id: Optional[int] = None) -> None:
    query = db.query(Doctor).filter(Doctor.user_id == user_id, func.lower(Doctor.name) == name.lower())
    if ignore_id is not None:
        query = query.filter(Doctor.id != ignore_id)
    if query.first() is not None:
        raise CareError("A doctor with this name already exists.", 409)


def owned_doctor(db: Session, user_id: int, doctor_id: int) -> Doctor:
    doctor = db.query(Doctor).filter(Doctor.id == doctor_id, Doctor.user_id == user_id).first()
    if doctor is None:
        raise CareError("The selected doctor could not be found.", 404)
    return doctor


def create_doctor(db: Session, user_id: int, data: DoctorCreate) -> Doctor:
    if data.field_id is not None:
        _owned_field(db, user_id, data.field_id)
    _check_doctor_name_free(db, user_id, data.name)
    doctor = Doctor(user_id=user_id, **_doctor_values(data))
    db.add(doctor)
    db.commit()
    db.refresh(doctor)
    return doctor


def update_doctor(db: Session, user_id: int, doctor_id: int, data: DoctorCreate) -> Doctor:
    doctor = owned_doctor(db, user_id, doctor_id)
    if data.field_id is not None:
        _owned_field(db, user_id, data.field_id)
    _check_doctor_name_free(db, user_id, data.name, ignore_id=doctor.id)
    for key, value in _doctor_values(data).items():
        setattr(doctor, key, value)
    db.commit()
    db.refresh(doctor)
    return doctor


def delete_doctor(db: Session, user_id: int, doctor_id: int) -> None:
    """Prescriptions and library medicines that pointed at this doctor are
    kept (their doctor link is cleared); appointments are deleted with it."""
    doctor = owned_doctor(db, user_id, doctor_id)
    db.delete(doctor)
    db.commit()


def update_field(db: Session, user_id: int, field_id: int, data: FieldUpdate) -> MedicalField:
    field = _owned_field(db, user_id, field_id)
    clash = (
        db.query(MedicalField)
        .filter(
            MedicalField.user_id == user_id,
            func.lower(MedicalField.name) == data.name.lower(),
            MedicalField.id != field.id,
        )
        .first()
    )
    if clash is not None:
        raise CareError("A medical field with this name already exists.", 409)
    field.name = data.name
    field.description = _clean(data.description)
    db.commit()
    db.refresh(field)
    return field


def delete_field(db: Session, user_id: int, field_id: int) -> None:
    """Records in the folder are kept; they simply become 'unfiled'."""
    field = _owned_field(db, user_id, field_id)
    db.delete(field)
    db.commit()


# ---------- Prescriptions ----------

def create_prescription(db: Session, user_id: int, data: PrescriptionCreate, today: date) -> Prescription:
    prescription_date = data.prescription_date or today
    if prescription_date > today + timedelta(days=1):
        raise CareError("The prescription date cannot be in the future.", 400)
    start_date = data.start_date or today

    if data.doctor_id is not None:
        doctor = db.query(Doctor).filter(Doctor.id == data.doctor_id, Doctor.user_id == user_id).first()
        if doctor is None:
            raise CareError("The selected doctor could not be found.", 404)
    if data.field_id is not None:
        _owned_field(db, user_id, data.field_id)

    prescription = Prescription(
        user_id=user_id,
        doctor_id=data.doctor_id,
        field_id=data.field_id,
        prescription_date=prescription_date,
        start_date=start_date,
        status=data.status,
        notes=_clean(data.notes),
    )

    for item in data.medicines:
        plans = generate_schedule(item.frequency, item.custom_slots, item.times, item.food_instruction)
        medicine = Medicine(
            user_id=user_id,
            name=item.name,
            strength=_clean(item.strength),
            form=item.form,
            dose_amount=round(item.dose_amount, 3),
            duration_days=item.duration_days,
            repeat_days=",".join(str(d) for d in item.repeat_days) if item.repeat_days else None,
            notes=_clean(item.notes),
        )
        brand_service.link_prescribed(db, medicine, item.brand_id)
        medicine.schedules = [
            MedicineSchedule(
                user_id=user_id,
                slot=plan.slot,
                dose_time=plan.dose_time,
                food_instruction=plan.food_instruction,
            )
            for plan in plans
        ]
        if item.initial_stock is not None:
            stock = item.initial_stock
            medicine.stock = MedicineStock(
                user_id=user_id,
                current_quantity=stock.quantity,
                unit=stock.unit,
                low_stock_threshold=stock.low_stock_threshold,
                remind_before_days=stock.remind_before_days,
                expiry_date=stock.expiry_date,
            )
        prescription.medicines.append(medicine)

    db.add(prescription)
    db.flush()  # assigns ids so the stock history rows can reference the medicines

    for medicine, item in zip(prescription.medicines, data.medicines):
        brand_service.record_prescribed_event(db, user_id, medicine)
        if item.purchased_brand_name:  # the 'Different brand?' field on the review screen
            brand_service.record_purchased_at_creation(db, user_id, medicine, item.purchased_brand_name, item.purchased_strength)
        if item.initial_stock is not None:
            db.add(
                StockMovement(
                    user_id=user_id,
                    medicine_id=medicine.id,
                    change=item.initial_stock.quantity,
                    quantity_after=item.initial_stock.quantity,
                    reason="initial",
                )
            )
    db.commit()
    return get_prescription(db, user_id, prescription.id)


def _prescription_query(db: Session):
    return db.query(Prescription).options(
        selectinload(Prescription.medicines).selectinload(Medicine.schedules),
        selectinload(Prescription.attachments),
        joinedload(Prescription.doctor),
        joinedload(Prescription.field),
    )


def _like(text: str) -> str:
    escaped = text.strip().lower().replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_")
    return f"%{escaped}%"


def list_prescriptions(
    db: Session,
    user_id: int,
    status: Optional[str] = None,
    q: Optional[str] = None,
    field_id: Optional[int] = None,
    doctor_id: Optional[int] = None,
    date_from: Optional[date] = None,
    date_to: Optional[date] = None,
) -> List[Prescription]:
    """Prescription history. `q` searches doctor, medicine, medical field and notes."""
    query = _prescription_query(db).filter(Prescription.user_id == user_id)
    if status is not None:
        query = query.filter(Prescription.status == status)
    if field_id is not None:
        query = query.filter(Prescription.field_id == field_id)
    if doctor_id is not None:
        query = query.filter(Prescription.doctor_id == doctor_id)
    if date_from is not None:
        query = query.filter(Prescription.prescription_date >= date_from)
    if date_to is not None:
        query = query.filter(Prescription.prescription_date <= date_to)
    if q and q.strip():
        pattern = _like(q)
        query = query.filter(
            or_(
                Prescription.doctor.has(func.lower(Doctor.name).like(pattern, escape="\\")),
                Prescription.field.has(func.lower(MedicalField.name).like(pattern, escape="\\")),
                Prescription.medicines.any(func.lower(Medicine.name).like(pattern, escape="\\")),
                func.lower(func.coalesce(Prescription.notes, "")).like(pattern, escape="\\"),
            )
        )
    return query.order_by(Prescription.prescription_date.desc(), Prescription.id.desc()).all()


def get_prescription(db: Session, user_id: int, prescription_id: int) -> Prescription:
    prescription = (
        _prescription_query(db)
        .filter(Prescription.id == prescription_id, Prescription.user_id == user_id)
        .first()
    )
    if prescription is None:
        raise CareError("Prescription not found.", 404)
    return prescription


def update_prescription(
    db: Session, user_id: int, prescription_id: int, data: PrescriptionUpdate, today: date
) -> Prescription:
    prescription = get_prescription(db, user_id, prescription_id)
    if data.prescription_date > today + timedelta(days=1):
        raise CareError("The prescription date cannot be in the future.", 400)
    if data.doctor_id is not None:
        owned_doctor(db, user_id, data.doctor_id)
    if data.field_id is not None:
        _owned_field(db, user_id, data.field_id)
    prescription.doctor_id = data.doctor_id
    prescription.field_id = data.field_id
    prescription.prescription_date = data.prescription_date
    prescription.notes = _clean(data.notes)
    db.commit()
    return get_prescription(db, user_id, prescription_id)


def set_prescription_status(db: Session, user_id: int, prescription_id: int, new_status: str) -> Prescription:
    prescription = get_prescription(db, user_id, prescription_id)
    if prescription.status != new_status:
        if new_status not in _ALLOWED_STATUS_CHANGES.get(prescription.status, set()):
            raise CareError("This prescription can't be changed to that status.", 400)
        prescription.status = new_status
        db.commit()
    return get_prescription(db, user_id, prescription_id)


def delete_prescription(db: Session, user_id: int, prescription_id: int) -> None:
    prescription = get_prescription(db, user_id, prescription_id)
    db.delete(prescription)
    db.commit()


# ---------- Serialising ----------

def medicine_out(medicine: Medicine, prescription: Prescription) -> MedicineOut:
    return MedicineOut(
        id=medicine.id,
        prescription_id=medicine.prescription_id,
        name=medicine.name,
        strength=medicine.strength,
        form=medicine.form,
        dose_amount=medicine.dose_amount,
        duration_days=medicine.duration_days,
        repeat_days=parse_repeat_days(medicine.repeat_days),
        start_date=prescription.start_date,
        end_date=course_end_date(prescription.start_date, medicine.duration_days),
        notes=medicine.notes,
        schedules=[ScheduleOut.model_validate(s) for s in medicine.schedules],
        generic_name=medicine.prescribed_generic_name,
        prescribed_brand_id=medicine.prescribed_brand_id,
        purchased_brand_id=medicine.purchased_brand_id,
        purchased_brand_name=medicine.purchased_brand_name,
        purchased_strength=medicine.purchased_strength,
        display_name=display_name(medicine),
        brand_changed=brand_changed(medicine),
        paused_since=paused_since(parse_ranges(medicine.pause_ranges)),
    )


def prescription_out(prescription: Prescription) -> PrescriptionOut:
    return PrescriptionOut(
        id=prescription.id,
        status=prescription.status,
        prescription_date=prescription.prescription_date,
        start_date=prescription.start_date,
        notes=prescription.notes,
        doctor_id=prescription.doctor_id,
        doctor_name=prescription.doctor.name if prescription.doctor else None,
        field_id=prescription.field_id,
        field_name=prescription.field.name if prescription.field else None,
        created_at=prescription.created_at,
        attachment_count=len(prescription.attachments),
        medicines=[medicine_out(m, prescription) for m in prescription.medicines],
    )
