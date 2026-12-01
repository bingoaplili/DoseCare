"""Medicine reference database: seed and search (Week 11)."""
import json
import os
from typing import Dict, Iterable, List, Optional, Sequence, Tuple

from sqlalchemy import func, or_
from sqlalchemy.orm import Session, selectinload

from ..models.drugs import DrugBrand, DrugGeneric, DrugGenericIngredient
from ..schemas.drugs import BrandOut, IngredientOut
from .drug_matching import GenericProfile, Ingredient, composition_key, normalize_name
from .errors import CareError

SEED_PATH = os.path.join(os.path.dirname(os.path.dirname(__file__)), "data", "medicine_seed.json")


def profile_of(generic: DrugGeneric) -> GenericProfile:
    return GenericProfile(
        ingredients=tuple(Ingredient(i.ingredient, i.strength_value, i.strength_unit) for i in generic.ingredients),
        dosage_form=generic.dosage_form,
        route=generic.route,
    )


def strength_label(ingredients: Sequence[Ingredient]) -> str:
    parts = [f"{i.value:g} {i.unit}" for i in ingredients if i.value is not None and i.unit]
    return " + ".join(parts)


def brand_out(brand: DrugBrand) -> BrandOut:
    g = brand.generic
    return BrandOut(
        id=brand.id,
        brand_name=brand.brand_name,
        manufacturer=brand.manufacturer,
        strength_label=brand.strength_label,
        generic_id=g.id,
        generic_name=g.name,
        dosage_form=g.dosage_form,
        route=g.route,
        is_combination=g.is_combination,
        ingredients=[IngredientOut(name=i.ingredient, strength_value=i.strength_value, strength_unit=i.strength_unit) for i in g.ingredients],
        verified=bool(brand.verified and g.verified),
    )


# ---------- writing (used by the seed loader and the CSV importer) ----------

def upsert_generic(
    db: Session,
    ingredients: Sequence[Ingredient],
    dosage_form: Optional[str],
    route: Optional[str],
    source: str,
    verified: bool = False,
) -> DrugGeneric:
    profile = GenericProfile(tuple(ingredients), dosage_form, route)
    key = composition_key(profile)
    generic = db.query(DrugGeneric).filter(DrugGeneric.composition_key == key).first()
    if generic is not None:
        return generic
    generic = DrugGeneric(
        name=" + ".join(i.name for i in ingredients),
        composition_key=key,
        dosage_form=dosage_form,
        route=route,
        is_combination=len(ingredients) > 1,
        source=source,
        verified=verified,
    )
    generic.ingredients = [
        DrugGenericIngredient(ingredient=i.name, strength_value=i.value, strength_unit=i.unit) for i in ingredients
    ]
    db.add(generic)
    db.flush()
    return generic


def upsert_brand(
    db: Session,
    brand_name: str,
    generic: DrugGeneric,
    manufacturer: Optional[str],
    source: str,
    verified: bool = False,
) -> DrugBrand:
    existing = (
        db.query(DrugBrand)
        .filter(func.lower(DrugBrand.brand_name) == brand_name.lower(), DrugBrand.generic_id == generic.id)
        .first()
    )
    if existing is not None:
        return existing
    brand = DrugBrand(
        brand_name=brand_name.strip(),
        generic_id=generic.id,
        manufacturer=manufacturer,
        strength_label=strength_label([Ingredient(i.ingredient, i.strength_value, i.strength_unit) for i in generic.ingredients]),
        source=source,
        verified=verified,
    )
    db.add(brand)
    db.flush()
    return brand


def seed_if_needed(db: Session, path: str = SEED_PATH) -> int:
    """Loads the starter file. Idempotent: rows that already exist are skipped."""
    if not os.path.exists(path):
        return 0
    with open(path, encoding="utf-8") as handle:
        data = json.load(handle)
    created = 0
    for entry in data.get("generics", []):
        ingredients = [Ingredient(n, v, u) for n, v, u in entry["ingredients"]]
        generic = upsert_generic(db, ingredients, entry.get("dosage_form"), entry.get("route"), "starter-seed (unverified)")
        for name, manufacturer in entry.get("brands", []):
            before = db.query(DrugBrand).filter(DrugBrand.generic_id == generic.id).count()
            upsert_brand(db, name, generic, manufacturer, "starter-seed (unverified)")
            created += db.query(DrugBrand).filter(DrugBrand.generic_id == generic.id).count() - before
    db.commit()
    return created


# ---------- reading ----------

def _brand_query(db: Session):
    return db.query(DrugBrand).options(selectinload(DrugBrand.generic).selectinload(DrugGeneric.ingredients))


def _escape(text: str) -> str:
    return text.strip().lower().replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_")


def search_brands(db: Session, q: str, limit: int = 15) -> List[BrandOut]:
    """Brand-name search (also finds brands by generic name). Names starting with q come first."""
    needle = _escape(q)
    if not needle:
        return []
    rows = (
        _brand_query(db)
        .join(DrugGeneric, DrugBrand.generic_id == DrugGeneric.id)
        .filter(
            or_(
                func.lower(DrugBrand.brand_name).like(f"%{needle}%", escape="\\"),
                func.lower(DrugGeneric.name).like(f"%{needle}%", escape="\\"),
            )
        )
        .limit(200)
        .all()
    )
    low = q.strip().lower()
    rows.sort(key=lambda b: (not b.brand_name.lower().startswith(low), b.brand_name.lower() != low, b.brand_name.lower()))
    return [brand_out(b) for b in rows[:limit]]


def get_brand(db: Session, brand_id: int) -> DrugBrand:
    brand = _brand_query(db).filter(DrugBrand.id == brand_id).first()
    if brand is None:
        raise CareError("That medicine brand could not be found.", 404)
    return brand


def brand_rows(db: Session) -> List[Dict]:
    """Plain rows for the prescription parser's name lookup."""
    return [
        dict(
            brand_id=b.id,
            brand_name=b.brand_name,
            strength_label=b.strength_label,
            generic_name=b.generic.name,
            manufacturer=b.manufacturer,
        )
        for b in _brand_query(db).all()
    ]


def resolve_brand(db: Session, name: str, strength: Optional[str]) -> Optional[DrugBrand]:
    """Links a typed medicine name to the database ONLY when it is unambiguous:
    an exact brand-name match that is a single product (or a single product
    at the typed strength). Similar names are never linked automatically."""
    matches = _brand_query(db).filter(func.lower(DrugBrand.brand_name) == name.strip().lower()).all()
    if len(matches) > 1 and strength:
        wanted = normalize_name(strength)
        matches = [m for m in matches if normalize_name(m.strength_label or "") == wanted]
    return matches[0] if len(matches) == 1 else None
