"""Medicine information library (Week 7): search, add, edit, delete."""
from typing import List, Optional

from fastapi import APIRouter, Depends, Query, Response, status
from sqlalchemy.orm import Session

from ..core.deps import get_current_user
from ..database.database import get_db
from ..models.user import User
from ..schemas.records import MedicineInfoIn, MedicineInfoOut
from ..services import medicine_info_service as service

router = APIRouter(prefix="/medicine-info", tags=["medicine-info"])


@router.get("", response_model=List[MedicineInfoOut])
def search(
    q: Optional[str] = Query(default=None, max_length=100, description="Medicine name (or category)"),
    category: Optional[str] = Query(default=None, max_length=60),
    form: Optional[str] = Query(default=None, max_length=20),
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    return service.list_infos(db, user.id, q, category, form)


@router.post("", response_model=MedicineInfoOut, status_code=status.HTTP_201_CREATED)
def create(data: MedicineInfoIn, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return service.create_info(db, user.id, data)


@router.get("/{info_id}", response_model=MedicineInfoOut)
def read(info_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return service.get_info(db, user.id, info_id)


@router.put("/{info_id}", response_model=MedicineInfoOut)
def update(
    info_id: int, data: MedicineInfoIn, db: Session = Depends(get_db), user: User = Depends(get_current_user)
):
    return service.update_info(db, user.id, info_id, data)


@router.delete("/{info_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete(info_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    service.delete_info(db, user.id, info_id)
    return Response(status_code=status.HTTP_204_NO_CONTENT)
