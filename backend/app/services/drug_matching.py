"""
Pure helpers for reading medicine names and strengths (no database, no FastAPI).
They normalise names, parse strengths such as "500 mg" or "2 mg/5 ml", and build the
composition key the medicine reference database uses to store each generic once.
They do NOT decide whether two medicines are equivalent: DoseCare only records which
brand the doctor prescribed and which brand the patient bought.
"""
import re
from dataclasses import dataclass
from typing import List, Optional, Sequence, Tuple

_STRENGTH_RE = re.compile(
    r"(\d+(?:[.,]\d+)?)\s*(mcg|µg|ug|mg|g|ml|iu|%)(?:\s*/\s*(\d+(?:[.,]\d+)?)?\s*(ml|g))?",
    re.IGNORECASE,
)


@dataclass(frozen=True)
class Ingredient:
    name: str
    value: Optional[float] = None
    unit: Optional[str] = None


@dataclass(frozen=True)
class GenericProfile:
    ingredients: Tuple[Ingredient, ...]
    dosage_form: Optional[str] = None
    route: Optional[str] = None

    @property
    def display_name(self) -> str:
        return " + ".join(i.name for i in self.ingredients)


def normalize_name(text: str) -> str:
    return re.sub(r"[^a-z0-9]+", " ", text.lower()).strip()


def parse_strength(text: Optional[str]) -> Tuple[Optional[float], Optional[str]]:
    """'500 mg' -> (500.0, 'mg'); '5 mg/5 ml' -> (5.0, 'mg/5ml'); unknown -> (None, None)."""
    if not text:
        return None, None
    match = _STRENGTH_RE.search(text.replace("µ", "u"))
    if not match:
        return None, None
    value = float(match.group(1).replace(",", "."))
    unit = match.group(2).lower().replace("ug", "mcg")
    if match.group(4):
        per = (match.group(3) or "1").replace(",", ".")
        per = per[:-2] if per.endswith(".0") else per
        unit = f"{unit}/{per}{match.group(4).lower()}"
    return value, unit


def _to_base(value: Optional[float], unit: Optional[str]) -> Optional[Tuple[float, str]]:
    """Compare mg with g and mcg fairly: weights are converted to mg."""
    if value is None or unit is None:
        return None
    if unit == "g":
        return round(value * 1000, 6), "mg"
    if unit == "mcg":
        return round(value / 1000, 6), "mg"
    return round(value, 6), unit


def composition_key(profile: GenericProfile) -> str:
    """A stable identifier for a generic: ingredients + strengths + form + route."""
    parts = []
    for ing in sorted(profile.ingredients, key=lambda i: normalize_name(i.name)):
        base = _to_base(ing.value, ing.unit)
        strength = f"{base[0]:g}{base[1]}" if base else "?"
        parts.append(f"{normalize_name(ing.name)}:{strength}")
    form = normalize_name(profile.dosage_form or "?")
    route = normalize_name(profile.route or "?")
    return "|".join(parts) + f"|{form}|{route}"
