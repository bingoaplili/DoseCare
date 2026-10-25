"""
Everything the Today tab needs in a single request.
"""
from datetime import date

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from ..core.deps import get_current_user, get_today
from ..database.database import get_db
from ..models.user import User
from ..schemas.stock import DashboardToday
from ..services import dashboard_service

router = APIRouter(prefix="/dashboard", tags=["dashboard"])


@router.get("/today", response_model=DashboardToday)
def today_summary(
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
    today: date = Depends(get_today),
):
    return dashboard_service.build_today(db, user.id, today)
