"""
Marking a dose as taken. This is what lowers the stock automatically.
"""
from datetime import date, timedelta
from typing import List, Optional

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from ..core.deps import get_current_user, get_today
from ..database.database import get_db
from ..models.user import User
from ..schemas.adherence import DoseHistoryItem, DoseLogIn, DoseLogOut, DoseStatusType
from ..schemas.stock import TakeDoseIn, TakeDoseOut, UndoDoseOut
from ..services import adherence_service, stock_service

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


@router.post("/log", response_model=DoseLogOut)
def log_dose(
    data: DoseLogIn,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
    today: date = Depends(get_today),
):
    """Mark a scheduled dose as taken, skipped or missed (Week 9)."""
    dose_log_id, status, stock = stock_service.set_dose_status(db, user.id, data, today)
    return DoseLogOut(dose_log_id=dose_log_id, status=status, stock=stock)


@router.get("/history", response_model=List[DoseHistoryItem])
def history(
    start: Optional[date] = None,
    end: Optional[date] = None,
    status: Optional[DoseStatusType] = None,
    q: Optional[str] = Query(default=None, max_length=100),
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
    today: date = Depends(get_today),
):
    """Dose activity, newest first. Defaults to the last 30 days."""
    last = end or today
    first = start or (last - timedelta(days=29))
    return adherence_service.dose_history(db, user.id, first, last, today, status, q)


@router.delete("/{dose_log_id}", response_model=UndoDoseOut)
def undo_dose(
    dose_log_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
    today: date = Depends(get_today),
):
    return UndoDoseOut(stock=stock_service.undo_dose(db, user.id, dose_log_id, today))
