"""
Weeks 8 and 10: the doctor organiser (doctor list/detail, appointment
history) and medical field folders. Folders never copy records: a folder is
simply every doctor / prescription / lab report / medicine that points at
that field, so nothing can be duplicated.
"""
from datetime import date, time
from typing import Dict, List, Optional

from sqlalchemy import func, or_
from sqlalchemy.orm import Session, joinedload, selectinload

from ..models.medication import Doctor, MedicalField, Medicine, Prescription
from ..models.records import Appointment, LabReport
from ..schemas.medication import DoctorOut, FieldOut
from ..schemas.records import (
    AppointmentIn,
    AppointmentOut,
    FollowUpIn,
    DoctorDetailOut,
    DoctorListItem,
    FolderDetail,
    FolderMedicine,
    FolderSummary,
    PrescriptionBrief,
)
from .appointment_logic import bucket, can_change_status, followup_error
from .errors import CareError
from .file_service import lab_report_out
from .medication_service import _like, owned_doctor


def prescription_brief(p: Prescription) -> PrescriptionBrief:
    return PrescriptionBrief(
        id=p.id,
        status=p.status,
        prescription_date=p.prescription_date,
        doctor_id=p.doctor_id,
        doctor_name=p.doctor.name if p.doctor else None,
        field_id=p.field_id,
        field_name=p.field.name if p.field else None,
        medicine_names=[m.name for m in p.medicines],
        attachment_count=len(p.attachments),
    )


def _brief_query(db: Session):
    return db.query(Prescription).options(
        selectinload(Prescription.medicines),
        selectinload(Prescription.attachments),
        joinedload(Prescription.doctor),
        joinedload(Prescription.field),
    )


# ---------- Doctors ----------

def _count_map(db: Session, column, model, user_id: int) -> Dict[int, int]:
    rows = (
        db.query(column, func.count(model.id))
        .filter(model.user_id == user_id, column.isnot(None))
        .group_by(column)
        .all()
    )
    return {key: count for key, count in rows}


def list_doctors(db: Session, user_id: int, q: Optional[str] = None) -> List[DoctorListItem]:
    query = db.query(Doctor).options(joinedload(Doctor.field)).filter(Doctor.user_id == user_id)
    if q and q.strip():
        pattern = _like(q)
        query = query.outerjoin(MedicalField, Doctor.field_id == MedicalField.id).filter(
            or_(
                func.lower(Doctor.name).like(pattern, escape="\\"),
                func.lower(func.coalesce(Doctor.specialization, "")).like(pattern, escape="\\"),
                func.lower(func.coalesce(MedicalField.name, "")).like(pattern, escape="\\"),
                func.lower(func.coalesce(Doctor.hospital, "")).like(pattern, escape="\\"),
            )
        )
    doctors = query.order_by(func.lower(Doctor.name)).all()
    appointments = _count_map(db, Appointment.doctor_id, Appointment, user_id)
    prescriptions = _count_map(db, Prescription.doctor_id, Prescription, user_id)
    result = []
    for d in doctors:
        item = DoctorListItem.model_validate(d)
        item.field_name = d.field.name if d.field else None
        item.appointment_count = appointments.get(d.id, 0)
        item.prescription_count = prescriptions.get(d.id, 0)
        result.append(item)
    return result


def doctor_detail(db: Session, user_id: int, doctor_id: int) -> DoctorDetailOut:
    doctor = owned_doctor(db, user_id, doctor_id)
    appointments = (
        db.query(Appointment)
        .filter(Appointment.user_id == user_id, Appointment.doctor_id == doctor.id)
        .order_by(Appointment.visit_date.desc(), Appointment.id.desc())
        .all()
    )
    prescriptions = (
        _brief_query(db)
        .filter(Prescription.user_id == user_id, Prescription.doctor_id == doctor.id)
        .order_by(Prescription.prescription_date.desc(), Prescription.id.desc())
        .all()
    )
    return DoctorDetailOut(
        doctor=DoctorOut.model_validate(doctor),
        field_name=doctor.field.name if doctor.field else None,
        appointments=[AppointmentOut.model_validate(a) for a in appointments],
        prescriptions=[prescription_brief(p) for p in prescriptions],
    )


def _apply(item: Appointment, data: AppointmentIn) -> None:
    item.visit_date = data.visit_date
    item.visit_time = data.visit_time
    item.reason = data.reason
    item.clinic = data.clinic
    item.location = data.location
    item.notes = data.notes
    if "follow_up_date" in data.model_fields_set or "follow_up_time" in data.model_fields_set:
        item.follow_up_date = data.follow_up_date
        item.follow_up_time = data.follow_up_time
    item.remind_day_before = data.remind_day_before
    item.remind_on_day = data.remind_on_day
    item.custom_reminder_at = data.custom_reminder_at


def _out(item: Appointment, doctor_name: Optional[str] = None) -> AppointmentOut:
    out = AppointmentOut.model_validate(item)
    out.doctor_name = doctor_name
    return out


def add_appointment(db: Session, user_id: int, doctor_id: int, data: AppointmentIn) -> Appointment:
    doctor = owned_doctor(db, user_id, doctor_id)
    item = Appointment(user_id=user_id, doctor_id=doctor.id, status=data.status or "scheduled")
    _apply(item, data)
    db.add(item)
    db.commit()
    db.refresh(item)
    return item


def update_appointment(db: Session, user_id: int, appointment_id: int, data: AppointmentIn) -> Appointment:
    """Edit or reschedule. The status only changes when the request sets it."""
    item = _owned_appointment(db, user_id, appointment_id)
    _apply(item, data)
    if data.status is not None:
        item.status = data.status
    db.commit()
    db.refresh(item)
    return item


def _owned_appointment(db: Session, user_id: int, appointment_id: int) -> Appointment:
    item = (
        db.query(Appointment)
        .filter(Appointment.id == appointment_id, Appointment.user_id == user_id)
        .first()
    )
    if item is None:
        raise CareError("Appointment not found.", 404)
    return item


def get_appointment(db: Session, user_id: int, appointment_id: int) -> AppointmentOut:
    item = _owned_appointment(db, user_id, appointment_id)
    doctor = db.query(Doctor).filter(Doctor.id == item.doctor_id).first()
    return _out(item, doctor.name if doctor else None)


def delete_appointment(db: Session, user_id: int, appointment_id: int) -> None:
    db.delete(_owned_appointment(db, user_id, appointment_id))
    db.commit()


def list_appointments(
    db: Session, user_id: int, today: date, scope: str = "all", doctor_id: Optional[int] = None
) -> List[AppointmentOut]:
    """scope: upcoming | history | all. Upcoming = scheduled and not in the past."""
    query = (
        db.query(Appointment, Doctor.name)
        .join(Doctor, Doctor.id == Appointment.doctor_id)
        .filter(Appointment.user_id == user_id)
    )
    if doctor_id is not None:
        query = query.filter(Appointment.doctor_id == doctor_id)
    rows = query.all()
    items = [_out(a, name) for a, name in rows]
    if scope in ("upcoming", "history"):
        items = [i for i in items if bucket(i.status, i.visit_date, today) == scope]
    far = time(23, 59)
    if scope == "upcoming":
        items.sort(key=lambda i: (i.visit_date, i.visit_time or far, i.id))
    else:
        items.sort(key=lambda i: (i.visit_date, i.visit_time or time(0, 0), i.id), reverse=True)
    return items


def set_status(db: Session, user_id: int, appointment_id: int, new_status: str) -> Appointment:
    item = _owned_appointment(db, user_id, appointment_id)
    error = can_change_status(item.status, new_status)
    if error:
        raise CareError(error, 409)
    item.status = new_status
    db.commit()
    db.refresh(item)
    return item


def create_follow_up(db: Session, user_id: int, appointment_id: int, data: FollowUpIn) -> Appointment:
    """Schedules the next appointment with the same doctor and links it to this one."""
    parent = _owned_appointment(db, user_id, appointment_id)
    error = followup_error(parent.visit_date, data.visit_date, None)
    if error:
        raise CareError(error, 400)
    child = Appointment(
        user_id=user_id,
        doctor_id=parent.doctor_id,
        status="scheduled",
        parent_id=parent.id,
        visit_date=data.visit_date,
        visit_time=data.visit_time,
        reason=data.reason or "Follow-up",
        clinic=data.clinic or parent.clinic,
        location=data.location or parent.location,
        notes=data.notes,
        remind_day_before=data.remind_day_before,
        remind_on_day=data.remind_on_day,
        custom_reminder_at=data.custom_reminder_at,
    )
    parent.follow_up_date = data.visit_date
    parent.follow_up_time = data.visit_time
    db.add(child)
    db.commit()
    db.refresh(child)
    return child


# ---------- Medical field folders ----------

def list_folders(db: Session, user_id: int) -> List[FolderSummary]:
    fields = (
        db.query(MedicalField)
        .filter(MedicalField.user_id == user_id)
        .order_by(func.lower(MedicalField.name))
        .all()
    )
    doctor_counts = _count_map(db, Doctor.field_id, Doctor, user_id)
    rx_counts = _count_map(db, Prescription.field_id, Prescription, user_id)
    lab_counts = _count_map(db, LabReport.field_id, LabReport, user_id)
    medicine_counts = dict(
        db.query(Prescription.field_id, func.count(Medicine.id))
        .join(Medicine, Medicine.prescription_id == Prescription.id)
        .filter(Prescription.user_id == user_id, Prescription.field_id.isnot(None))
        .group_by(Prescription.field_id)
        .all()
    )
    return [
        FolderSummary(
            id=f.id,
            name=f.name,
            description=f.description,
            doctor_count=doctor_counts.get(f.id, 0),
            prescription_count=rx_counts.get(f.id, 0),
            lab_report_count=lab_counts.get(f.id, 0),
            medicine_count=medicine_counts.get(f.id, 0),
        )
        for f in fields
    ]


def folder_detail(db: Session, user_id: int, field_id: int) -> FolderDetail:
    field = (
        db.query(MedicalField)
        .filter(MedicalField.id == field_id, MedicalField.user_id == user_id)
        .first()
    )
    if field is None:
        raise CareError("The selected medical field could not be found.", 404)

    prescriptions = (
        _brief_query(db)
        .filter(Prescription.user_id == user_id, Prescription.field_id == field.id)
        .order_by(Prescription.prescription_date.desc(), Prescription.id.desc())
        .all()
    )
    prescribing_ids = {p.doctor_id for p in prescriptions if p.doctor_id is not None}
    doctors = (
        db.query(Doctor)
        .filter(
            Doctor.user_id == user_id,
            or_(Doctor.field_id == field.id, Doctor.id.in_(prescribing_ids) if prescribing_ids else False),
        )
        .order_by(func.lower(Doctor.name))
        .all()
    )
    reports = (
        db.query(LabReport)
        .options(joinedload(LabReport.field))
        .filter(LabReport.user_id == user_id, LabReport.field_id == field.id)
        .order_by(LabReport.report_date.desc(), LabReport.id.desc())
        .all()
    )
    medicines = [
        FolderMedicine(
            medicine_id=m.id,
            name=m.name,
            strength=m.strength,
            form=m.form,
            prescription_id=p.id,
            prescription_status=p.status,
        )
        for p in prescriptions
        for m in p.medicines
    ]
    return FolderDetail(
        field=FieldOut.model_validate(field),
        doctors=[DoctorOut.model_validate(d) for d in doctors],
        prescriptions=[prescription_brief(p) for p in prescriptions],
        lab_reports=[lab_report_out(r) for r in reports],
        medicines=medicines,
    )
