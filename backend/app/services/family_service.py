"""
Family sharing (database layer). Every rule that protects the owner's data lives HERE
and in the routes, never in the Flutter app:

* a viewer can only open a share whose viewer_id is their own account AND status is 'accepted';
* revoking takes effect on the next request (status is checked on every call);
* the family routes only READ - there is no code path from a share to a write;
* every access, and every refused access, is written to family_access_logs.
"""
from datetime import date, datetime, timedelta
from typing import List, Optional

from sqlalchemy import func
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session, joinedload, selectinload

from ..models.family import FamilyAccessLog, FamilyShare
from ..models.medication import Medicine
from ..models.user import User
from ..schemas.family import SharedAdherenceOut, SharedDoseOut, SharedMedicinesOut, ShareOut
from . import adherence_service
from .brand_names import brand_changed, display_name, display_strength
from .errors import CareError
from .family_logic import (
    ACCEPTED, ACTIVE_STATUSES, OWNER, PENDING, PERM_ADHERENCE, VIEWER, FamilyRuleError, can_view, next_status,
    project_medicine, validate_permissions,
)
from .medication_service import parse_repeat_days
from .schedule_logic import course_end_date


def _log(db: Session, share: FamilyShare, actor_id: int, action: str) -> None:
    db.add(FamilyAccessLog(share_id=share.id, owner_id=share.owner_id, actor_id=actor_id, action=action))


def _rule(error: FamilyRuleError) -> CareError:
    return CareError(str(error), 400)


def _out(share: FamilyShare, names: dict, for_owner: bool) -> ShareOut:
    return ShareOut(
        id=share.id,
        status=share.status,
        permissions=list(share.permissions),
        created_at=share.created_at,
        responded_at=share.responded_at,
        invitee_email=share.invitee_email if for_owner else None,
        owner_name=None if for_owner else names.get(share.owner_id),
        viewer_name=names.get(share.viewer_id) if for_owner and share.viewer_id else None,
    )


def _names(db: Session, ids) -> dict:
    ids = [i for i in set(ids) if i]
    return {u.id: u.full_name for u in db.query(User).filter(User.id.in_(ids)).all()} if ids else {}


def _owned_share(db: Session, share_id: int, owner_id: int) -> FamilyShare:
    share = db.query(FamilyShare).filter(FamilyShare.id == share_id, FamilyShare.owner_id == owner_id).first()
    if share is None:
        raise CareError("Sharing record not found.", 404)  # also returned for someone else's record
    return share


# ---------- invitations ----------
def invite(db: Session, owner: User, email: str, permissions: List[str]) -> ShareOut:
    email = email.strip().lower()
    if email == owner.email.lower():
        raise CareError("You cannot share with your own account.", 400)
    try:
        chosen = validate_permissions(permissions)
    except FamilyRuleError as error:
        raise _rule(error)
    exists = (
        db.query(FamilyShare.id)
        .filter(FamilyShare.owner_id == owner.id, FamilyShare.invitee_email == email, FamilyShare.status.in_(ACTIVE_STATUSES))
        .first()
    )
    if exists:
        raise CareError("You already have a pending or active share with this e-mail address.", 409)
    share = FamilyShare(owner_id=owner.id, invitee_email=email, status=PENDING, permissions=chosen)
    db.add(share)
    try:
        db.flush()
    except IntegrityError:
        db.rollback()
        raise CareError("You already have a pending or active share with this e-mail address.", 409)
    _log(db, share, owner.id, "invited")
    db.commit()
    return _out(share, {}, True)


def sent(db: Session, owner: User) -> List[ShareOut]:
    rows = db.query(FamilyShare).filter(FamilyShare.owner_id == owner.id).order_by(FamilyShare.id.desc()).all()
    names = _names(db, [r.viewer_id for r in rows])
    return [_out(r, names, True) for r in rows]


def received_pending(db: Session, me: User) -> List[ShareOut]:
    rows = (
        db.query(FamilyShare)
        .filter(FamilyShare.invitee_email == me.email.lower(), FamilyShare.status == PENDING)
        .order_by(FamilyShare.id.desc())
        .all()
    )
    names = _names(db, [r.owner_id for r in rows])
    return [_out(r, names, False) for r in rows]


def shared_with_me(db: Session, me: User) -> List[ShareOut]:
    rows = db.query(FamilyShare).filter(FamilyShare.viewer_id == me.id, FamilyShare.status == ACCEPTED).all()
    names = _names(db, [r.owner_id for r in rows])
    return [_out(r, names, False) for r in rows]


def _respond(db: Session, share_id: int, me: User, action: str) -> ShareOut:
    share = db.query(FamilyShare).filter(FamilyShare.id == share_id).first()
    # Only the invited address may answer; anyone else gets the same "not found".
    if share is None or share.invitee_email != me.email.lower():
        raise CareError("Invitation not found.", 404)
    try:
        share.status = next_status(share.status, action, VIEWER)
    except FamilyRuleError as error:
        raise _rule(error)
    share.responded_at = func.now()
    if action == "accept":
        share.viewer_id = me.id
    _log(db, share, me.id, "accepted" if action == "accept" else "rejected")
    db.commit()
    db.refresh(share)
    return _out(share, _names(db, [share.owner_id]), False)


def accept(db: Session, share_id: int, me: User) -> ShareOut:
    return _respond(db, share_id, me, "accept")


def reject(db: Session, share_id: int, me: User) -> ShareOut:
    return _respond(db, share_id, me, "reject")


def cancel(db: Session, share_id: int, owner: User) -> ShareOut:
    share = _owned_share(db, share_id, owner.id)
    try:
        share.status = next_status(share.status, "cancel", OWNER)
    except FamilyRuleError as error:
        raise _rule(error)
    share.ended_at = func.now()
    _log(db, share, owner.id, "cancelled")
    db.commit()
    return _out(share, {}, True)


def end_share(db: Session, share_id: int, me: User) -> ShareOut:
    """Owner revokes, or the family member leaves. Access stops immediately."""
    share = db.query(FamilyShare).filter(FamilyShare.id == share_id).first()
    if share is None or me.id not in (share.owner_id, share.viewer_id):
        raise CareError("Sharing record not found.", 404)
    is_owner = me.id == share.owner_id
    try:
        share.status = next_status(share.status, "revoke" if is_owner else "leave", OWNER if is_owner else VIEWER)
    except FamilyRuleError as error:
        raise _rule(error)
    share.ended_at = func.now()
    _log(db, share, me.id, "revoked" if is_owner else "left")
    db.commit()
    return _out(share, _names(db, [share.viewer_id]), is_owner)


def set_permissions(db: Session, share_id: int, owner: User, permissions: List[str]) -> ShareOut:
    share = _owned_share(db, share_id, owner.id)
    if share.status not in ACTIVE_STATUSES:
        raise CareError("This share is no longer active.", 400)
    try:
        share.permissions = validate_permissions(permissions)
    except FamilyRuleError as error:
        raise _rule(error)
    _log(db, share, owner.id, "permissions_changed")
    db.commit()
    return _out(share, _names(db, [share.viewer_id]), True)


# ---------- read-only views for the family member ----------
def _viewer_share(db: Session, share_id: int, me: User) -> FamilyShare:
    share = db.query(FamilyShare).filter(FamilyShare.id == share_id, FamilyShare.viewer_id == me.id).first()
    if share is None:
        raise CareError("Sharing record not found.", 404)  # not yours (or does not exist): same answer
    if not can_view(share.status):
        _log(db, share, me.id, "denied")
        db.commit()
        raise CareError("This person is no longer sharing their information with you.", 403)
    return share


def shared_medicines(db: Session, share_id: int, me: User) -> SharedMedicinesOut:
    share = _viewer_share(db, share_id, me)
    medicines = (
        db.query(Medicine)
        .options(selectinload(Medicine.schedules), joinedload(Medicine.prescription))
        .filter(Medicine.user_id == share.owner_id)
        .order_by(Medicine.id)
        .all()
    )
    permissions = list(share.permissions)
    result = []
    for m in medicines:
        rx = m.prescription
        if rx.status == "draft":
            continue  # an unconfirmed draft is never shared
        raw = {
            "medicine_id": m.id,
            "active_name": display_name(m),
            "active_strength": display_strength(m),
            "form": m.form,
            "course_status": rx.status,
            "prescribed_name": m.name,
            "prescribed_strength": m.strength,
            "generic_name": m.prescribed_generic_name,
            "brand_changed": brand_changed(m),
            "dose_amount": m.dose_amount,
            "duration_days": m.duration_days,
            "start_date": rx.start_date,
            "end_date": course_end_date(rx.start_date, m.duration_days),
            "repeat_days": parse_repeat_days(m.repeat_days),
            "reminder_times": [{"slot": s.slot, "time": s.dose_time.strftime("%H:%M")} for s in m.schedules],
            "notes": m.notes,
            "food_instructions": {s.slot: s.food_instruction for s in m.schedules},
            "prescription_date": rx.prescription_date,
            "doctor_name": rx.doctor.name if rx.doctor else None,
        }
        result.append(project_medicine(raw, permissions))
    _log(db, share, me.id, "viewed_medicines")
    db.commit()
    owner_name = _names(db, [share.owner_id]).get(share.owner_id, "")
    return SharedMedicinesOut(share_id=share.id, owner_name=owner_name, permissions=permissions, medicines=result)


def shared_adherence(db: Session, share_id: int, me: User, days: int, today: date) -> SharedAdherenceOut:
    share = _viewer_share(db, share_id, me)
    if PERM_ADHERENCE not in share.permissions:
        _log(db, share, me.id, "denied")
        db.commit()
        raise CareError("This person has not shared their adherence history with you.", 403)
    start = today - timedelta(days=days)
    history = adherence_service.dose_history(db, share.owner_id, start, today, today)
    _log(db, share, me.id, "viewed_adherence")
    db.commit()
    return SharedAdherenceOut(
        share_id=share.id,
        owner_name=_names(db, [share.owner_id]).get(share.owner_id, ""),
        start=start,
        end=today,
        doses=[
            SharedDoseOut(
                medicine_id=h.medicine_id, medicine_name=h.medicine_name, slot=h.slot, dose_date=h.dose_date,
                scheduled_time=h.scheduled_time, status=h.status, acted_at=h.acted_at,
            )
            for h in history
        ],
    )
