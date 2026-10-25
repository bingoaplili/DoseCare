"""
Medicine stock tracker and refill reminders (Week 6).
"""
from datetime import date
from typing import List

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from ..core.deps import get_current_user, get_today
from ..database.database import get_db
from ..models.user import User
from ..schemas.medication import StockIn
from ..schemas.stock import RefillIn, SnoozeIn, StockMovementOut, StockView
from ..services import stock_service

router = APIRouter(prefix="/stocks", tags=["stocks"])


@router.get("", response_model=List[StockView])
def list_stocks(
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
    today: date = Depends(get_today),
):
    return stock_service.list_stock_views(db, user.id, today)


@router.put("/{medicine_id}", response_model=StockView)
def save_stock(
    medicine_id: int,
    data: StockIn,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
    today: date = Depends(get_today),
):
    return stock_service.set_stock(db, user.id, medicine_id, data, today)


@router.post("/{medicine_id}/refill", response_model=StockView)
def refill(
    medicine_id: int,
    data: RefillIn,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
    today: date = Depends(get_today),
):
    return stock_service.refill_stock(db, user.id, medicine_id, data.quantity, data.note, today)


@router.post("/{medicine_id}/snooze", response_model=StockView)
def snooze(
    medicine_id: int,
    data: SnoozeIn,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
    today: date = Depends(get_today),
):
    return stock_service.snooze_reminder(db, user.id, medicine_id, data.days, today)


@router.get("/{medicine_id}/history", response_model=List[StockMovementOut])
def history(
    medicine_id: int,
    limit: int = Query(default=50, ge=1, le=200),
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    return stock_service.stock_history(db, user.id, medicine_id, limit)
