"""Which name to show for a medicine (Week 11). Duck-typed so it needs no imports."""
from .drug_matching import normalize_name


def display_name(medicine) -> str:
    """The brand the patient actually takes; falls back to the prescribed name."""
    return medicine.purchased_brand_name or medicine.name


def display_strength(medicine):
    if medicine.purchased_brand_name:
        return medicine.purchased_strength or medicine.strength
    return medicine.strength


def brand_changed(medicine) -> bool:
    if not medicine.purchased_brand_name:
        return False
    same_name = normalize_name(medicine.purchased_brand_name) == normalize_name(medicine.name)
    same_strength = normalize_name(medicine.purchased_strength or medicine.strength or "") == normalize_name(
        medicine.strength or ""
    )
    return not (same_name and same_strength)
