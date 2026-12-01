"""
Pydantic schemas for fields, doctors, prescriptions, medicines and schedules.
"""
from datetime import date, datetime, time
from typing import Dict, List, Literal, Optional

from pydantic import BaseModel, EmailStr, Field, field_serializer, field_validator, model_validator

from ..services.schedule_logic import ScheduleError, generate_schedule, normalize_repeat_days

FormType = Literal["tablet", "capsule", "liquid", "topical", "other"]
SlotType = Literal["morning", "afternoon", "night", "extra1", "extra2", "extra3"]
FoodType = Literal["before_food", "after_food", "with_food", "any"]
FrequencyType = Literal["once_daily", "twice_daily", "three_times_daily", "four_times_daily", "custom"]
UnitType = Literal["tablets", "capsules", "ml", "drops", "units"]
PrescriptionStatus = Literal["draft", "active", "completed"]


# ---------- Medical fields and doctors ----------

class FieldCreate(BaseModel):
    name: str = Field(min_length=1, max_length=80)
    description: Optional[str] = Field(default=None, max_length=255)

    @field_validator("name")
    @classmethod
    def _strip_name(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("Name is required.")
        return value


class FieldOut(BaseModel):
    id: int
    name: str
    description: Optional[str] = None

    model_config = {"from_attributes": True}


class DoctorCreate(BaseModel):
    """Used for both creating (POST) and fully updating (PUT) a doctor.
    Week 5 only sent name / field_id / hospital; the rest is optional."""

    name: str = Field(min_length=1, max_length=120)
    field_id: Optional[int] = None
    hospital: Optional[str] = Field(default=None, max_length=160)
    specialization: Optional[str] = Field(default=None, max_length=120)
    phone: Optional[str] = Field(default=None, max_length=40)
    email: Optional[EmailStr] = None
    address: Optional[str] = Field(default=None, max_length=255)
    notes: Optional[str] = Field(default=None, max_length=1000)

    @field_validator("name")
    @classmethod
    def _strip_name(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("Name is required.")
        return value

    @field_validator("email", mode="before")
    @classmethod
    def _blank_email_is_none(cls, value):
        if isinstance(value, str) and not value.strip():
            return None
        return value


class DoctorOut(BaseModel):
    id: int
    name: str
    field_id: Optional[int] = None
    hospital: Optional[str] = None
    specialization: Optional[str] = None
    phone: Optional[str] = None
    email: Optional[str] = None
    address: Optional[str] = None
    notes: Optional[str] = None

    model_config = {"from_attributes": True}


# ---------- Stock input (shared with the stock endpoints) ----------

class StockIn(BaseModel):
    quantity: float = Field(ge=0, le=100000)
    unit: UnitType
    low_stock_threshold: float = Field(default=5, ge=0, le=100000)
    remind_before_days: int = Field(default=3, ge=0, le=60)
    expiry_date: Optional[date] = None


# ---------- Medicines and schedules ----------

class MedicineIn(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    strength: Optional[str] = Field(default=None, max_length=60)
    form: FormType = "tablet"
    dose_amount: float = Field(default=1, gt=0, le=1000)
    frequency: FrequencyType = "once_daily"
    custom_slots: Optional[List[SlotType]] = None
    times: Optional[Dict[SlotType, str]] = None  # {"morning": "07:30"}
    food_instruction: FoodType = "any"
    duration_days: Optional[int] = Field(default=None, ge=1, le=3650)
    repeat_days: Optional[List[int]] = None  # Monday=0 ... Sunday=6; None = every day
    notes: Optional[str] = Field(default=None, max_length=255)
    initial_stock: Optional[StockIn] = None
    # Week 11: the database brand the user picked (optional). When omitted, an
    # unambiguous exact name match is linked automatically.
    brand_id: Optional[int] = None
    # The brand the patient actually bought (optional). Recorded separately; never replaces `name`.
    purchased_brand_name: Optional[str] = Field(default=None, max_length=120)
    purchased_strength: Optional[str] = Field(default=None, max_length=60)

    @field_validator("name")
    @classmethod
    def _strip_name(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("Medicine name is required.")
        return value

    @model_validator(mode="after")
    def _check_schedule(self) -> "MedicineIn":
        # Validate once here so a bad schedule is a clean 422 response.
        try:
            generate_schedule(self.frequency, self.custom_slots, self.times, self.food_instruction)
            self.repeat_days = normalize_repeat_days(self.repeat_days)
        except ScheduleError as error:
            raise ValueError(str(error))
        return self


class PrescriptionCreate(BaseModel):
    doctor_id: Optional[int] = None
    field_id: Optional[int] = None
    prescription_date: Optional[date] = None
    start_date: Optional[date] = None
    status: Literal["draft", "active"] = "active"
    notes: Optional[str] = Field(default=None, max_length=500)
    medicines: List[MedicineIn] = Field(min_length=1, max_length=20)


class PrescriptionUpdate(BaseModel):
    """Edits the prescription record itself (not its medicines or schedules,
    which would change stock and dose history)."""

    doctor_id: Optional[int] = None
    field_id: Optional[int] = None
    prescription_date: date
    notes: Optional[str] = Field(default=None, max_length=500)


class PrescriptionStatusUpdate(BaseModel):
    status: PrescriptionStatus


class ScheduleOut(BaseModel):
    id: int
    slot: SlotType
    dose_time: time
    food_instruction: FoodType

    model_config = {"from_attributes": True}

    @field_serializer("dose_time")
    def _format_time(self, value: time) -> str:
        return value.strftime("%H:%M")


class MedicineOut(BaseModel):
    id: int
    prescription_id: int
    name: str
    strength: Optional[str] = None
    form: str
    dose_amount: float
    duration_days: Optional[int] = None
    repeat_days: List[int] = []
    start_date: date
    end_date: Optional[date] = None
    notes: Optional[str] = None
    schedules: List[ScheduleOut] = []
    # Week 11: name/strength above are what was PRESCRIBED.
    generic_name: Optional[str] = None
    prescribed_brand_id: Optional[int] = None
    purchased_brand_id: Optional[int] = None
    purchased_brand_name: Optional[str] = None
    purchased_strength: Optional[str] = None
    display_name: Optional[str] = None
    brand_changed: bool = False
    paused_since: Optional[date] = None  # set while this medicine's reminders are paused


class PrescriptionOut(BaseModel):
    id: int
    status: str
    prescription_date: date
    start_date: date
    notes: Optional[str] = None
    doctor_id: Optional[int] = None
    doctor_name: Optional[str] = None
    field_id: Optional[int] = None
    field_name: Optional[str] = None
    created_at: Optional[datetime] = None
    attachment_count: int = 0
    medicines: List[MedicineOut] = []


class ReminderTimesIn(BaseModel):
    """New times for the dose slots a medicine already has (the number of doses is not changed)."""

    times: Dict[SlotType, str] = Field(min_length=1)
