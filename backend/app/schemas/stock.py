"""
Pydantic schemas for the Week 6 stock tracker, refill reminders and the
"mark dose as taken" action.
"""
from datetime import date, datetime
from typing import List, Literal, Optional

from pydantic import BaseModel, Field

from .medication import SlotType


class RefillIn(BaseModel):
    quantity: float = Field(gt=0, le=100000)
    note: Optional[str] = Field(default=None, max_length=160)


class SnoozeIn(BaseModel):
    days: int = Field(ge=1, le=14)


class StockView(BaseModel):
    """One row of the Rx Stocks tab: a medicine plus its stock and refill status."""

    medicine_id: int
    medicine_name: str
    strength: Optional[str] = None
    form: str
    dose_amount: float
    doses_per_day: int
    has_stock: bool
    quantity: Optional[float] = None
    unit: Optional[str] = None
    low_stock_threshold: Optional[float] = None
    remind_before_days: int = 3
    expiry_date: Optional[date] = None
    level: Literal["no_stock", "ok", "low", "out"]
    refill_due: bool = False
    needs_attention: bool = False
    snoozed: bool = False
    snoozed_until: Optional[date] = None
    estimated_runout_date: Optional[date] = None
    days_left: Optional[int] = None
    refill_reminder_date: Optional[date] = None
    course_covered: bool = False
    # Week 11: medicine_name/strength are the brand actually purchased.
    prescribed_name: Optional[str] = None
    prescribed_strength: Optional[str] = None
    generic_name: Optional[str] = None
    brand_changed: bool = False


class StockMovementOut(BaseModel):
    id: int
    change: float
    quantity_after: float
    reason: str
    note: Optional[str] = None
    created_at: Optional[datetime] = None

    model_config = {"from_attributes": True}


class TakeDoseIn(BaseModel):
    medicine_id: int
    slot: SlotType
    dose_date: Optional[date] = None


class TakeDoseOut(BaseModel):
    dose_log_id: int
    stock: Optional[StockView] = None


class DoseView(BaseModel):
    medicine_id: int
    medicine_name: str
    strength: Optional[str] = None
    form: str
    dose_amount: float
    unit: str
    slot: SlotType
    dose_time: str  # "HH:MM"
    food_instruction: str
    taken: bool
    # pending | taken | skipped | missed (Week 9). `taken` is kept for older clients.
    status: str = "pending"
    dose_log_id: Optional[int] = None
    taken_at: Optional[datetime] = None
    # Week 11: medicine_name is the brand actually taken; these keep the prescription visible.
    prescribed_name: Optional[str] = None
    prescribed_strength: Optional[str] = None
    generic_name: Optional[str] = None
    brand_changed: bool = False


class ActivityView(BaseModel):
    kind: str
    title: str
    at: Optional[datetime] = None


class DashboardToday(BaseModel):
    for_date: date
    doses: List[DoseView] = []
    active_medicine_count: int = 0
    needs_attention_count: int = 0
    recent_activity: List[ActivityView] = []


class UndoDoseOut(BaseModel):
    stock: Optional[StockView] = None
