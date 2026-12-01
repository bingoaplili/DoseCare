"""Adherence dashboard (Week 10). All figures come from real dose logs."""
from datetime import date

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from ..core.deps import get_current_user, get_today
from ..database.database import get_db
from ..models.user import User
from ..schemas.adherence import AdherenceOut
from ..services import adherence_service

router = APIRouter(prefix="/adherence", tags=["adherence"])


@router.get("", response_model=AdherenceOut)
def adherence(
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
    today: date = Depends(get_today),
):
    return adherence_service.build_adherence(db, user.id, today)
