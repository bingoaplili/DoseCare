"""
Prescribed medicine vs. purchased brand (Week 11).

* medicine.name / strength = what the doctor prescribed. They are never changed here.
* medicine.purchased_* = the brand the patient actually bought and takes.
* Every link or change is written to medicine_brand_history.
"""
from datetime import date
from typing import List, Optional

from sqlalchemy.orm import Session

from ..models.drugs import DrugBrand, MedicineBrandEvent
from ..models.medication import Medicine
from ..schemas.drugs import BrandHistoryOut, BrandStateOut, PurchasedBrandIn
from ..schemas.medication import StockIn
from . import drug_service
from .brand_names import brand_changed, display_name, display_strength
from .errors import CareError


def _stock():
    """Imported lazily: stock_service imports medication_service, which imports this module."""
    from . import stock_service

    return stock_service


def owned_medicine(db: Session, user_id: int, medicine_id: int) -> Medicine:
    return _stock().owned_medicine(db, user_id, medicine_id)


# ---------- when a prescription is created ----------

def link_prescribed(db: Session, medicine: Medicine, brand_id: Optional[int]) -> None:
    """Identify the prescribed medicine in the database. A chosen brand_id is
    used as given; otherwise only an unambiguous exact name match is linked."""
    brand: Optional[DrugBrand] = None
    if brand_id is not None:
        brand = drug_service.get_brand(db, brand_id)
    else:
        brand = drug_service.resolve_brand(db, medicine.name, medicine.strength)
    if brand is None:
        return
    medicine.prescribed_brand_id = brand.id
    medicine.generic_id = brand.generic_id
    medicine.prescribed_generic_name = brand.generic.name


def record_prescribed_event(db: Session, user_id: int, medicine: Medicine) -> None:
    db.add(
        MedicineBrandEvent(
            user_id=user_id,
            medicine_id=medicine.id,
            event="prescribed",
            brand_id=medicine.prescribed_brand_id,
            brand_name=medicine.name,
            strength=medicine.strength,
            generic_name=medicine.prescribed_generic_name,
        )
    )


def record_purchased_at_creation(db: Session, user_id: int, medicine: Medicine, brand_name: str, strength: Optional[str]) -> None:
    """The patient entered the brand they bought while reviewing the prescription. The prescribed
    name and strength on the medicine are left exactly as written; nothing is compared."""
    name = brand_name.strip()
    if not name:
        return
    medicine.purchased_brand_name = name
    medicine.purchased_strength = (strength or "").strip() or medicine.strength
    db.add(
        MedicineBrandEvent(
            user_id=user_id,
            medicine_id=medicine.id,
            event="purchased",
            brand_name=name,
            strength=medicine.purchased_strength,
        )
    )


# ---------- state ----------

def state_out(medicine: Medicine, stock=None) -> BrandStateOut:
    return BrandStateOut(
        medicine_id=medicine.id,
        prescribed_name=medicine.name,
        prescribed_strength=medicine.strength,
        prescribed_brand_id=medicine.prescribed_brand_id,
        generic_name=medicine.prescribed_generic_name,
        purchased_brand_id=medicine.purchased_brand_id,
        purchased_brand_name=medicine.purchased_brand_name,
        purchased_strength=medicine.purchased_strength,
        display_name=display_name(medicine),
        brand_changed=brand_changed(medicine),
        stock=stock,
    )


def get_state(db: Session, user_id: int, medicine_id: int) -> BrandStateOut:
    return state_out(owned_medicine(db, user_id, medicine_id))


def history(db: Session, user_id: int, medicine_id: int) -> List[BrandHistoryOut]:
    owned_medicine(db, user_id, medicine_id)
    rows = (
        db.query(MedicineBrandEvent)
        .filter(MedicineBrandEvent.user_id == user_id, MedicineBrandEvent.medicine_id == medicine_id)
        .order_by(MedicineBrandEvent.id.desc())
        .all()
    )
    return [BrandHistoryOut.model_validate(r) for r in rows]


# ---------- changing the purchased brand ----------

def change_purchased_brand(
    db: Session, user_id: int, medicine_id: int, data: PurchasedBrandIn, today: date
) -> BrandStateOut:
    """Record which brand the patient actually bought. The prescription itself is untouched,
    and nothing is compared: the user is simply recording what they bought."""
    medicine = owned_medicine(db, user_id, medicine_id)

    # A brand picked from the medicine database only fills in its name; nothing is compared.
    brand: Optional[DrugBrand] = drug_service.get_brand(db, data.brand_id) if data.brand_id is not None else None

    name = brand.brand_name if brand is not None else data.brand_name
    strength = data.strength or (brand.strength_label if brand is not None else None) or medicine.strength
    first = medicine.purchased_brand_name is None

    medicine.purchased_brand_id = brand.id if brand is not None else None
    medicine.purchased_brand_name = name
    medicine.purchased_strength = strength
    db.add(
        MedicineBrandEvent(
            user_id=user_id,
            medicine_id=medicine.id,
            event="purchased" if first else "changed",
            brand_id=medicine.purchased_brand_id,
            brand_name=name,
            strength=strength,
            generic_name=brand.generic.name if brand is not None else None,
            note=data.note,
        )
    )
    db.commit()

    stock_view = None
    if data.quantity is not None:
        label = f"Bought {name}" + (f" {strength}" if strength else "")
        if medicine.stock is None:
            stock_view = _stock().set_stock(
                db, user_id, medicine.id,
                StockIn(quantity=data.quantity, unit=_stock().default_unit(medicine.form)), today,
            )
        else:
            stock_view = _stock().refill_stock(db, user_id, medicine.id, data.quantity, label, today)
    elif medicine.stock is not None:
        stock_view = _stock()._view_for(db, user_id, medicine.id, today)

    db.refresh(medicine)
    return state_out(medicine, stock=stock_view)
