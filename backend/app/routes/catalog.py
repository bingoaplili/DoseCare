"""
Medical fields and doctors, so a prescription can be linked to a doctor and
a field (Week 5). The full doctor organizer arrives in a later week.
"""
from typing import List

from fastapi import APIRouter, Depends, status
from sqlalchemy.orm import Session

from ..core.deps import get_current_user
from ..database.database import get_db
from ..models.user import User
from ..schemas.medication import DoctorCreate, DoctorOut, FieldCreate, FieldOut
from ..services import medication_service

router = APIRouter(tags=["catalog"])


@router.get("/fields", response_model=List[FieldOut])
def list_fields(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return medication_service.list_fields(db, user.id)


@router.post("/fields", response_model=FieldOut, status_code=status.HTTP_201_CREATED)
def create_field(data: FieldCreate, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return medication_service.create_field(db, user.id, data)


@router.get("/doctors", response_model=List[DoctorOut])
def list_doctors(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return medication_service.list_doctors(db, user.id)


@router.post("/doctors", response_model=DoctorOut, status_code=status.HTTP_201_CREATED)
def create_doctor(data: DoctorCreate, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return medication_service.create_doctor(db, user.id, data)
