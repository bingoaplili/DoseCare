"""Schemas for the dose log (Week 9) and the adherence dashboard (Week 10)."""
from datetime import date, datetime
from typing import List, Literal, Optional

from pydantic import BaseModel

from .medication import SlotType
from .stock import StockView

DoseStatusType = Literal["taken", "skipped", "missed"]


class DoseLogIn(BaseModel):
    medicine_id: int
    slot: SlotType
    dose_date: Optional[date] = None
    status: DoseStatusType


class DoseLogOut(BaseModel):
    dose_log_id: int
    status: str
    stock: Optional[StockView] = None


class DoseHistoryItem(BaseModel):
    dose_log_id: Optional[int] = None  # None for an automatic "missed" (never logged)
    medicine_id: int
    medicine_name: str
    slot: SlotType
    dose_date: date
    scheduled_time: str  # "HH:MM"
    status: str  # taken | skipped | missed
    logged: bool  # False = counted as missed because no action was recorded
    acted_at: Optional[datetime] = None


class CountsOut(BaseModel):
    scheduled: int = 0
    taken: int = 0
    skipped: int = 0
    missed: int = 0
    percent: Optional[float] = None  # None = nothing scheduled yet


class DayPoint(CountsOut):
    day: date


class PeriodPoint(CountsOut):
    start: date
    label: str


class MedicineAdherence(CountsOut):
    medicine_id: int
    name: str


class AdherenceOut(BaseModel):
    for_date: date
    overall: CountsOut
    last_7_days: CountsOut
    last_30_days: CountsOut
    this_week: CountsOut
    this_month: CountsOut
    daily: List[DayPoint] = []  # last 30 days, oldest first
    weekly: List[PeriodPoint] = []  # last 8 weeks, oldest first
    monthly: List[PeriodPoint] = []  # last 6 months, oldest first
    by_medicine: List[MedicineAdherence] = []  # last 30 days
    streak_days: int = 0
    tracking_since: Optional[date] = None
