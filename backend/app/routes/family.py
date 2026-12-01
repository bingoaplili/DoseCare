"""Family sharing endpoints. The /family/shared/* routes are READ-ONLY by design (GET only)."""
from datetime import date
from typing import List

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from ..core.deps import get_current_user
from ..database.database import get_db
from ..models.user import User
from ..schemas.family import InviteIn, PermissionsIn, SharedAdherenceOut, SharedMedicinesOut, ShareOut
from ..services import family_service

router = APIRouter(prefix="/family", tags=["family"])


# ----- owner -----
@router.post("/invitations", response_model=ShareOut, status_code=201)
def invite(data: InviteIn, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return family_service.invite(db, user, data.email, data.permissions)


@router.get("/invitations/sent", response_model=List[ShareOut])
def sent(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return family_service.sent(db, user)


@router.post("/invitations/{share_id}/cancel", response_model=ShareOut)
def cancel(share_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return family_service.cancel(db, share_id, user)


@router.put("/shares/{share_id}/permissions", response_model=ShareOut)
def permissions(share_id: int, data: PermissionsIn, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return family_service.set_permissions(db, share_id, user, data.permissions)


@router.delete("/shares/{share_id}", response_model=ShareOut)
def end_share(share_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    """Owner revokes access, or the family member leaves. Takes effect immediately."""
    return family_service.end_share(db, share_id, user)


# ----- family member -----
@router.get("/invitations/received", response_model=List[ShareOut])
def received(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return family_service.received_pending(db, user)


@router.post("/invitations/{share_id}/accept", response_model=ShareOut)
def accept(share_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return family_service.accept(db, share_id, user)


@router.post("/invitations/{share_id}/reject", response_model=ShareOut)
def reject(share_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return family_service.reject(db, share_id, user)


@router.get("/shared-with-me", response_model=List[ShareOut])
def shared_with_me(db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return family_service.shared_with_me(db, user)


@router.get("/shared/{share_id}/medicines", response_model=SharedMedicinesOut)
def shared_medicines(share_id: int, db: Session = Depends(get_db), user: User = Depends(get_current_user)):
    return family_service.shared_medicines(db, share_id, user)


@router.get("/shared/{share_id}/adherence", response_model=SharedAdherenceOut)
def shared_adherence(
    share_id: int,
    days: int = Query(default=14, ge=1, le=90),
    today: date = Query(description="The viewer's current local date"),
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
):
    return family_service.shared_adherence(db, share_id, user, days, today)
