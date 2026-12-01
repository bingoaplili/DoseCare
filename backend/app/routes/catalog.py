"""
Medical fields and doctors. Week 5 created them so a prescription could be
linked to a doctor and a field; Weeks 8 and 10 add the Doctor Organiser
(edit, delete, search, detail, appointment history) and medical field
folders (edit, delete, folder contents).
"""
from typing import List, Optional

from datetime import date

from fastapi import APIRouter, Depends, Query, Response, status
from sqlalchemy.orm import Session

from ..core.deps import get_current_user, get_today
from ..database.database import get_db
from ..models.user import User
from ..schemas.medication import DoctorCreate, DoctorOut, FieldCreate, FieldOut
from ..schemas.records import (
    AppointmentIn,
    AppointmentOut,
    AppointmentStatusIn,
    FollowUpIn,
    DoctorDetailOut,
    DoctorListItem,
    FieldUpdate,
    FolderDetail,
    FolderSummary,
)
from ..services import medication_service, organizer_service

router = APIRouter(tags=["catalog"])


# ---------- Medical fields ----------

@router.get("/fields", response_model=List[FieldOut])
def list_fields(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return medication_service.list_fields(db, user.id)


@router.post("/fields", response_model=FieldOut, status_code=status.HTTP_201_CREATED)
def create_field(data: FieldCreate, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return medication_service.create_field(db, user.id, data)


# NOTE: "/fields/folders" must be declared before "/fields/{field_id}".
@router.get("/fields/folders", response_model=List[FolderSummary])
def list_folders(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return organizer_service.list_folders(db, user.id)


@router.get("/fields/{field_id}/folder", response_model=FolderDetail)
def folder_detail(field_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return organizer_service.folder_detail(db, user.id, field_id)


@router.put("/fields/{field_id}", response_model=FieldOut)
def update_field(
    field_id: int, data: FieldUpdate, db: Session = Depends(get_db), user: User = Depends(get_current_user)
):
    return medication_service.update_field(db, user.id, field_id, data)


@router.delete("/fields/{field_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_field(field_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    medication_service.delete_field(db, user.id, field_id)
    return Response(status_code=status.HTTP_204_NO_CONTENT)


# ---------- Doctors ----------

@router.get("/doctors", response_model=List[DoctorListItem])
def list_doctors(
    q: Optional[str] = Query(default=None, max_length=100),
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    return organizer_service.list_doctors(db, user.id, q)


@router.post("/doctors", response_model=DoctorOut, status_code=status.HTTP_201_CREATED)
def create_doctor(data: DoctorCreate, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return medication_service.create_doctor(db, user.id, data)


@router.get("/doctors/{doctor_id}", response_model=DoctorDetailOut)
def doctor_detail(doctor_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return organizer_service.doctor_detail(db, user.id, doctor_id)


@router.put("/doctors/{doctor_id}", response_model=DoctorOut)
def update_doctor(
    doctor_id: int, data: DoctorCreate, db: Session = Depends(get_db), user: User = Depends(get_current_user)
):
    return medication_service.update_doctor(db, user.id, doctor_id, data)


@router.delete("/doctors/{doctor_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_doctor(doctor_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    medication_service.delete_doctor(db, user.id, doctor_id)
    return Response(status_code=status.HTTP_204_NO_CONTENT)


# ---------- Appointment history ----------

@router.post(
    "/doctors/{doctor_id}/appointments", response_model=AppointmentOut, status_code=status.HTTP_201_CREATED
)
def add_appointment(
    doctor_id: int, data: AppointmentIn, db: Session = Depends(get_db), user: User = Depends(get_current_user)
):
    return organizer_service.add_appointment(db, user.id, doctor_id, data)


@router.get("/appointments", response_model=List[AppointmentOut])
def list_appointments(
    scope: str = Query(default="all", pattern="^(all|upcoming|history)$"),
    doctor_id: Optional[int] = None,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
    today: date = Depends(get_today),
):
    """All appointments with the doctor's name. upcoming = scheduled and not in the past."""
    return organizer_service.list_appointments(db, user.id, today, scope, doctor_id)


@router.get("/appointments/{appointment_id}", response_model=AppointmentOut)
def get_appointment(appointment_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return organizer_service.get_appointment(db, user.id, appointment_id)


@router.patch("/appointments/{appointment_id}/status", response_model=AppointmentOut)
def set_appointment_status(
    appointment_id: int,
    data: AppointmentStatusIn,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    """Mark an appointment completed, cancelled, or scheduled again."""
    organizer_service.set_status(db, user.id, appointment_id, data.status)
    return organizer_service.get_appointment(db, user.id, appointment_id)


@router.post(
    "/appointments/{appointment_id}/follow-up", response_model=AppointmentOut, status_code=status.HTTP_201_CREATED
)
def create_follow_up(
    appointment_id: int, data: FollowUpIn, db: Session = Depends(get_db), user: User = Depends(get_current_user)
):
    """Schedule the next appointment with the same doctor, linked to this one."""
    child = organizer_service.create_follow_up(db, user.id, appointment_id, data)
    return organizer_service.get_appointment(db, user.id, child.id)


@router.put("/appointments/{appointment_id}", response_model=AppointmentOut)
def update_appointment(
    appointment_id: int, data: AppointmentIn, db: Session = Depends(get_db), user: User = Depends(get_current_user)
):
    return organizer_service.update_appointment(db, user.id, appointment_id, data)


@router.delete("/appointments/{appointment_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_appointment(appointment_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    organizer_service.delete_appointment(db, user.id, appointment_id)
    return Response(status_code=status.HTTP_204_NO_CONTENT)
