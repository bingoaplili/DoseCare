"""
Marking a dose as taken. This is what lowers the stock automatically.
"""
from datetime import date

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from ..core.deps import get_current_user, get_today
from ..database.database import get_db
from ..models.user import User
from ..schemas.stock import TakeDoseIn, TakeDoseOut, UndoDoseOut
from ..services import stock_service

router = APIRouter(prefix="/doses", tags=["doses"])


@router.post("/take", response_model=TakeDoseOut)
def take_dose(
    data: TakeDoseIn,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
    today: date = Depends(get_today),
):
    dose_log_id, stock = stock_service.take_dose(db, user.id, data, today)
    return TakeDoseOut(dose_log_id=dose_log_id, stock=stock)


@router.delete("/{dose_log_id}", response_model=UndoDoseOut)
def undo_dose(
    dose_log_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
    today: date = Depends(get_today),
):
    return UndoDoseOut(stock=stock_service.undo_dose(db, user.id, dose_log_id, today))
