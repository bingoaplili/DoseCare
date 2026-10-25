"""
Business logic for medical fields, doctors, prescriptions, medicines and
their auto-generated schedules (Week 5). Routes stay thin and call here.
"""
from datetime import date, timedelta
from typing import List, Optional

from sqlalchemy import func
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
    ScheduleOut,
)
from .errors import CareError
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


def create_doctor(db: Session, user_id: int, data: DoctorCreate) -> Doctor:
    if data.field_id is not None:
        _owned_field(db, user_id, data.field_id)
    existing = (
        db.query(Doctor)
        .filter(Doctor.user_id == user_id, func.lower(Doctor.name) == data.name.lower())
        .first()
    )
    if existing is not None:
        raise CareError("A doctor with this name already exists.", 409)
    doctor = Doctor(
        user_id=user_id,
        name=data.name,
        field_id=data.field_id,
        hospital=_clean(data.hospital),
    )
    db.add(doctor)
    db.commit()
    db.refresh(doctor)
    return doctor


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
        joinedload(Prescription.doctor),
        joinedload(Prescription.field),
    )


def list_prescriptions(db: Session, user_id: int, status: Optional[str] = None) -> List[Prescription]:
    query = _prescription_query(db).filter(Prescription.user_id == user_id)
    if status is not None:
        query = query.filter(Prescription.status == status)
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
        medicines=[medicine_out(m, prescription) for m in prescription.medicines],
    )
