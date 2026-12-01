"""Medicine reference database: search (Week 11)."""
from typing import List

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from ..core.deps import get_current_user
from ..database.database import get_db
from ..models.user import User
from ..schemas.drugs import BrandOut
from ..services import drug_service

router = APIRouter(prefix="/drugs", tags=["drugs"])


@router.get("/search", response_model=List[BrandOut])
def search(
    q: str = Query(min_length=1, max_length=100),
    limit: int = Query(default=15, ge=1, le=50),
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    return drug_service.search_brands(db, q, limit)


@router.get("/brands/{brand_id}", response_model=BrandOut)
def brand(brand_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return drug_service.brand_out(drug_service.get_brand(db, brand_id))
