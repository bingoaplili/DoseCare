"""Prescribed vs. purchased brand for one medicine (Week 11)."""
from datetime import date
from typing import List

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from ..core.deps import get_current_user, get_today
from ..database.database import get_db
from ..models.user import User
from ..schemas.drugs import BrandHistoryOut, BrandStateOut, PurchasedBrandIn
from ..schemas.medication import MedicineOut, ReminderTimesIn
from ..services import brand_service, reminder_edit_service

router = APIRouter(prefix="/medicines", tags=["medicines"])


@router.get("/{medicine_id}/brand", response_model=BrandStateOut)
def brand_state(medicine_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return brand_service.get_state(db, user.id, medicine_id)


@router.put("/{medicine_id}/purchased-brand", response_model=BrandStateOut)
def change_purchased_brand(
    medicine_id: int,
    data: PurchasedBrandIn,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
    today: date = Depends(get_today),
):
    """Record the brand actually bought. The prescription is not changed and nothing is compared."""
    return brand_service.change_purchased_brand(db, user.id, medicine_id, data, today)


@router.get("/{medicine_id}/brand-history", response_model=List[BrandHistoryOut])
def brand_history(medicine_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return brand_service.history(db, user.id, medicine_id)


@router.post("/{medicine_id}/pause", response_model=MedicineOut)
def pause(medicine_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user), today: date = Depends(get_today)):
    """Pause this medicine's reminders from today. Recorded doses are kept."""
    return reminder_edit_service.pause(db, user.id, medicine_id, today)


@router.post("/{medicine_id}/resume", response_model=MedicineOut)
def resume(medicine_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user), today: date = Depends(get_today)):
    return reminder_edit_service.resume(db, user.id, medicine_id, today)


@router.put("/{medicine_id}/reminder-times", response_model=MedicineOut)
def reminder_times(medicine_id: int, data: ReminderTimesIn, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return reminder_edit_service.set_times(db, user.id, medicine_id, data)
