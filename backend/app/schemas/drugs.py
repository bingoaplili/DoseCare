"""Schemas for the medicine database, prescription-scan parsing and brand changes (Week 11)."""
from datetime import datetime
from typing import List, Optional

from pydantic import BaseModel, Field, field_validator, model_validator

from .stock import StockView


class IngredientOut(BaseModel):
    name: str
    strength_value: Optional[float] = None
    strength_unit: Optional[str] = None


class BrandOut(BaseModel):
    id: int
    brand_name: str
    manufacturer: Optional[str] = None
    strength_label: Optional[str] = None
    generic_id: int
    generic_name: str
    dosage_form: Optional[str] = None
    route: Optional[str] = None
    is_combination: bool = False
    ingredients: List[IngredientOut] = []
    verified: bool = False


# ---------- prescription scan ----------

class ScanParseIn(BaseModel):
    text: str = Field(min_length=1, max_length=20000)


class CandidateOut(BaseModel):
    brand_id: int
    brand_name: str
    strength_label: Optional[str] = None
    generic_name: str
    manufacturer: Optional[str] = None
    exact: bool


class ScanItemOut(BaseModel):
    raw_line: str
    name: str
    form: Optional[str] = None
    strength: Optional[str] = None
    dose_amount: Optional[float] = None
    frequency: Optional[str] = None
    custom_slots: Optional[List[str]] = None
    duration_days: Optional[int] = None
    food_instruction: Optional[str] = None
    instructions: List[str] = []
    match_status: str  # matched | uncertain | unknown
    selected: Optional[CandidateOut] = None
    candidates: List[CandidateOut] = []
    uncertain_fields: List[str] = []
    needs_review: bool = True


class ScanParseOut(BaseModel):
    items: List[ScanItemOut] = []
    unparsed_lines: List[str] = []
    doctor_name: Optional[str] = None
    notice: str = (
        "These details were read automatically and may be wrong. "
        "Check every medicine, dose and schedule before saving."
    )


# ---------- purchased brand ----------

class PurchasedBrandIn(BaseModel):
    brand_id: Optional[int] = None
    brand_name: Optional[str] = Field(default=None, max_length=120)
    strength: Optional[str] = Field(default=None, max_length=60)
    quantity: Optional[float] = Field(default=None, gt=0, le=100000)  # units bought, added to stock
    note: Optional[str] = Field(default=None, max_length=255)

    @field_validator("brand_name", "strength", "note")
    @classmethod
    def _clean(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        value = value.strip()
        return value or None

    @model_validator(mode="after")
    def _need_a_brand(self) -> "PurchasedBrandIn":
        if self.brand_id is None and not self.brand_name:
            raise ValueError("Choose a brand or type its name.")
        return self


class BrandStateOut(BaseModel):
    medicine_id: int
    prescribed_name: str
    prescribed_strength: Optional[str] = None
    prescribed_brand_id: Optional[int] = None
    generic_name: Optional[str] = None
    purchased_brand_id: Optional[int] = None
    purchased_brand_name: Optional[str] = None
    purchased_strength: Optional[str] = None
    display_name: str
    brand_changed: bool = False
    stock: Optional[StockView] = None


class BrandHistoryOut(BaseModel):
    id: int
    event: str
    brand_id: Optional[int] = None
    brand_name: str
    strength: Optional[str] = None
    generic_name: Optional[str] = None
    note: Optional[str] = None
    created_at: Optional[datetime] = None

    model_config = {"from_attributes": True}
