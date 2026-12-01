"""
Prescription entry and listing (Week 5). Creating a prescription also
generates each medicine's Morning / Afternoon / Night schedule.
"""
from datetime import date
from typing import List, Optional

from fastapi import APIRouter, Depends, Query, Request, Response, status
from sqlalchemy.orm import Session

from ..core.deps import get_current_user, get_today
from ..core.uploads import read_limited_body
from ..database.database import get_db
from ..models.user import User
from ..schemas.medication import (
    PrescriptionCreate,
    PrescriptionOut,
    PrescriptionStatus,
    PrescriptionStatusUpdate,
    PrescriptionUpdate,
)
from ..schemas.records import AttachmentOut
from ..services import file_service, medication_service

router = APIRouter(prefix="/prescriptions", tags=["prescriptions"])


@router.get("", response_model=List[PrescriptionOut])
def list_prescriptions(
    status_filter: Optional[PrescriptionStatus] = Query(default=None, alias="status"),
    q: Optional[str] = Query(default=None, max_length=100, description="Search doctor, medicine, field, notes"),
    field_id: Optional[int] = None,
    doctor_id: Optional[int] = None,
    date_from: Optional[date] = None,
    date_to: Optional[date] = None,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    items = medication_service.list_prescriptions(
        db, user.id, status_filter, q, field_id, doctor_id, date_from, date_to
    )
    return [medication_service.prescription_out(p) for p in items]


@router.post("", response_model=PrescriptionOut, status_code=status.HTTP_201_CREATED)
def create_prescription(
    data: PrescriptionCreate,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
    today: date = Depends(get_today),
):
    created = medication_service.create_prescription(db, user.id, data, today)
    return medication_service.prescription_out(created)


@router.get("/{prescription_id}", response_model=PrescriptionOut)
def get_prescription(
    prescription_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    return medication_service.prescription_out(medication_service.get_prescription(db, user.id, prescription_id))


@router.put("/{prescription_id}", response_model=PrescriptionOut)
def update_prescription(
    prescription_id: int,
    data: PrescriptionUpdate,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
    today: date = Depends(get_today),
):
    updated = medication_service.update_prescription(db, user.id, prescription_id, data, today)
    return medication_service.prescription_out(updated)


@router.patch("/{prescription_id}/status", response_model=PrescriptionOut)
def update_status(
    prescription_id: int,
    data: PrescriptionStatusUpdate,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    updated = medication_service.set_prescription_status(db, user.id, prescription_id, data.status)
    return medication_service.prescription_out(updated)


@router.delete("/{prescription_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_prescription(
    prescription_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    medication_service.delete_prescription(db, user.id, prescription_id)
    return Response(status_code=status.HTTP_204_NO_CONTENT)


# ---------- Photo / PDF attachments (Week 8) ----------

@router.get("/{prescription_id}/attachments", response_model=List[AttachmentOut])
def list_attachments(
    prescription_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    return file_service.list_attachments(db, user.id, prescription_id)


@router.post(
    "/{prescription_id}/attachments", response_model=AttachmentOut, status_code=status.HTTP_201_CREATED
)
async def upload_attachment(
    prescription_id: int,
    request: Request,
    filename: Optional[str] = Query(default=None, max_length=200),
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    """The request body is the raw file; the app sends the original name in ?filename=."""
    data = await read_limited_body(request)
    return file_service.add_attachment(db, user.id, prescription_id, data, filename)
