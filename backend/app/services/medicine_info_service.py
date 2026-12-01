"""Business logic for the Week 7 medicine information library."""
from typing import List, Optional

from sqlalchemy import func, or_
from sqlalchemy.orm import Session, joinedload

from ..models.medication import Prescription
from ..models.records import MedicineInfo
from ..schemas.records import MedicineInfoIn, MedicineInfoOut
from .errors import CareError
from .medication_service import _like, owned_doctor


def _query(db: Session):
    return db.query(MedicineInfo).options(
        joinedload(MedicineInfo.doctor),
        joinedload(MedicineInfo.prescription).joinedload(Prescription.doctor),
    )


def to_out(info: MedicineInfo) -> MedicineInfoOut:
    label = None
    if info.prescription is not None:
        who = info.prescription.doctor.name if info.prescription.doctor else "Prescription"
        label = f"{who} • {info.prescription.prescription_date.isoformat()}"
    return MedicineInfoOut(
        id=info.id,
        name=info.name,
        dosage=info.dosage,
        form=info.form,
        category=info.category,
        notes=info.notes,
        doctor_id=info.doctor_id,
        doctor_name=info.doctor.name if info.doctor else None,
        prescription_id=info.prescription_id,
        prescription_label=label,
        created_at=info.created_at,
    )


def _owned(db: Session, user_id: int, info_id: int) -> MedicineInfo:
    info = _query(db).filter(MedicineInfo.id == info_id, MedicineInfo.user_id == user_id).first()
    if info is None:
        raise CareError("Medicine information not found.", 404)
    return info


def _validate_links(db: Session, user_id: int, data: MedicineInfoIn) -> None:
    if data.doctor_id is not None:
        owned_doctor(db, user_id, data.doctor_id)
    if data.prescription_id is not None:
        found = (
            db.query(Prescription.id)
            .filter(Prescription.id == data.prescription_id, Prescription.user_id == user_id)
            .first()
        )
        if found is None:
            raise CareError("The selected prescription could not be found.", 404)


def _check_duplicate(db: Session, user_id: int, data: MedicineInfoIn, ignore_id: Optional[int] = None) -> None:
    query = db.query(MedicineInfo.id).filter(
        MedicineInfo.user_id == user_id,
        func.lower(MedicineInfo.name) == data.name.lower(),
        func.lower(func.coalesce(MedicineInfo.dosage, "")) == (data.dosage or "").lower(),
    )
    if ignore_id is not None:
        query = query.filter(MedicineInfo.id != ignore_id)
    if query.first() is not None:
        raise CareError("This medicine is already in your library with the same dosage.", 409)


def list_infos(
    db: Session,
    user_id: int,
    q: Optional[str] = None,
    category: Optional[str] = None,
    form: Optional[str] = None,
) -> List[MedicineInfoOut]:
    query = _query(db).filter(MedicineInfo.user_id == user_id)
    if category:
        query = query.filter(func.lower(MedicineInfo.category) == category.strip().lower())
    if form:
        query = query.filter(MedicineInfo.form == form)
    if q and q.strip():
        pattern = _like(q)
        query = query.filter(
            or_(
                func.lower(MedicineInfo.name).like(pattern, escape="\\"),
                func.lower(func.coalesce(MedicineInfo.category, "")).like(pattern, escape="\\"),
            )
        )
    rows = query.order_by(func.lower(MedicineInfo.name), MedicineInfo.id).all()
    return [to_out(r) for r in rows]


def get_info(db: Session, user_id: int, info_id: int) -> MedicineInfoOut:
    return to_out(_owned(db, user_id, info_id))


def create_info(db: Session, user_id: int, data: MedicineInfoIn) -> MedicineInfoOut:
    _validate_links(db, user_id, data)
    _check_duplicate(db, user_id, data)
    info = MedicineInfo(user_id=user_id, **data.model_dump())
    db.add(info)
    db.commit()
    return get_info(db, user_id, info.id)


def update_info(db: Session, user_id: int, info_id: int, data: MedicineInfoIn) -> MedicineInfoOut:
    info = _owned(db, user_id, info_id)
    _validate_links(db, user_id, data)
    _check_duplicate(db, user_id, data, ignore_id=info.id)
    for key, value in data.model_dump().items():
        setattr(info, key, value)
    db.commit()
    return get_info(db, user_id, info_id)


def delete_info(db: Session, user_id: int, info_id: int) -> None:
    info = _owned(db, user_id, info_id)
    db.delete(info)
    db.commit()
