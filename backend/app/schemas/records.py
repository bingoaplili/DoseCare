"""
Pydantic schemas for Weeks 7-10: medicine library, appointments, attachments,
lab reports and medical-field folders.
"""
from datetime import date, datetime, time
from typing import List, Literal, Optional

from pydantic import BaseModel, Field, field_serializer, field_validator, model_validator

from ..services.appointment_logic import followup_error

from .medication import DoctorOut, FieldOut, FormType


def _clean(value: Optional[str]) -> Optional[str]:
    if value is None:
        return None
    value = value.strip()
    return value or None


# ---------- Week 7: medicine information ----------

class MedicineInfoIn(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    dosage: Optional[str] = Field(default=None, max_length=80)
    form: FormType = "tablet"
    category: Optional[str] = Field(default=None, max_length=60)
    notes: Optional[str] = Field(default=None, max_length=1000)
    doctor_id: Optional[int] = None
    prescription_id: Optional[int] = None

    @field_validator("name")
    @classmethod
    def _name(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("Medicine name is required.")
        return value

    @field_validator("dosage", "category", "notes")
    @classmethod
    def _optional_text(cls, value: Optional[str]) -> Optional[str]:
        return _clean(value)


class MedicineInfoOut(BaseModel):
    id: int
    name: str
    dosage: Optional[str] = None
    form: str
    category: Optional[str] = None
    notes: Optional[str] = None
    doctor_id: Optional[int] = None
    doctor_name: Optional[str] = None
    prescription_id: Optional[int] = None
    prescription_label: Optional[str] = None
    created_at: Optional[datetime] = None


# ---------- Week 8: appointments, doctor detail, attachments ----------

AppointmentStatus = Literal["scheduled", "completed", "cancelled"]


class AppointmentIn(BaseModel):
    """Create or fully update an appointment. Everything but the date is optional,
    so the Week 8 'add a visit' form keeps working."""

    visit_date: date
    visit_time: Optional[time] = None
    reason: Optional[str] = Field(default=None, max_length=160)  # purpose
    clinic: Optional[str] = Field(default=None, max_length=160)
    location: Optional[str] = Field(default=None, max_length=255)
    notes: Optional[str] = Field(default=None, max_length=1000)
    status: Optional[AppointmentStatus] = None
    follow_up_date: Optional[date] = None
    follow_up_time: Optional[time] = None
    remind_day_before: bool = True
    remind_on_day: bool = True
    custom_reminder_at: Optional[datetime] = None  # local wall-clock time, no timezone

    @field_validator("reason", "clinic", "location", "notes")
    @classmethod
    def _optional_text(cls, value: Optional[str]) -> Optional[str]:
        return _clean(value)

    @model_validator(mode="after")
    def _check_followup(self) -> "AppointmentIn":
        error = followup_error(self.visit_date, self.follow_up_date, self.follow_up_time)
        if error:
            raise ValueError(error)
        return self


class FollowUpIn(BaseModel):
    """The next appointment, created from an existing one."""

    visit_date: date
    visit_time: Optional[time] = None
    reason: Optional[str] = Field(default=None, max_length=160)
    clinic: Optional[str] = Field(default=None, max_length=160)
    location: Optional[str] = Field(default=None, max_length=255)
    notes: Optional[str] = Field(default=None, max_length=1000)
    remind_day_before: bool = True
    remind_on_day: bool = True
    custom_reminder_at: Optional[datetime] = None

    @field_validator("reason", "clinic", "location", "notes")
    @classmethod
    def _optional_text(cls, value: Optional[str]) -> Optional[str]:
        return _clean(value)


class AppointmentStatusIn(BaseModel):
    status: AppointmentStatus


class AppointmentOut(BaseModel):
    id: int
    doctor_id: int
    doctor_name: Optional[str] = None
    visit_date: date
    visit_time: Optional[time] = None
    reason: Optional[str] = None
    clinic: Optional[str] = None
    location: Optional[str] = None
    notes: Optional[str] = None
    status: str = "scheduled"
    follow_up_date: Optional[date] = None
    follow_up_time: Optional[time] = None
    parent_id: Optional[int] = None
    remind_day_before: bool = False
    remind_on_day: bool = False
    custom_reminder_at: Optional[datetime] = None

    model_config = {"from_attributes": True}

    @field_serializer("visit_time", "follow_up_time")
    def _hm(self, value: Optional[time]) -> Optional[str]:
        return value.strftime("%H:%M") if value else None


class PrescriptionBrief(BaseModel):
    id: int
    status: str
    prescription_date: date
    doctor_id: Optional[int] = None
    doctor_name: Optional[str] = None
    field_id: Optional[int] = None
    field_name: Optional[str] = None
    medicine_names: List[str] = []
    attachment_count: int = 0


class DoctorDetailOut(BaseModel):
    doctor: DoctorOut
    field_name: Optional[str] = None
    appointments: List[AppointmentOut] = []
    prescriptions: List[PrescriptionBrief] = []


class DoctorListItem(DoctorOut):
    field_name: Optional[str] = None
    appointment_count: int = 0
    prescription_count: int = 0


class AttachmentOut(BaseModel):
    id: int
    prescription_id: int
    filename: str
    content_type: str
    size_bytes: int
    created_at: Optional[datetime] = None

    model_config = {"from_attributes": True}


# ---------- Week 9: lab reports ----------

class LabReportIn(BaseModel):
    title: str = Field(min_length=1, max_length=160)
    report_type: Optional[str] = Field(default=None, max_length=60)
    report_date: date
    field_id: Optional[int] = None
    notes: Optional[str] = Field(default=None, max_length=1000)

    @field_validator("title")
    @classmethod
    def _title(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("Title is required.")
        return value

    @field_validator("report_type", "notes")
    @classmethod
    def _optional_text(cls, value: Optional[str]) -> Optional[str]:
        return _clean(value)


class LabReportOut(BaseModel):
    id: int
    title: str
    report_type: Optional[str] = None
    report_date: date
    field_id: Optional[int] = None
    field_name: Optional[str] = None
    notes: Optional[str] = None
    has_file: bool = False
    filename: Optional[str] = None
    content_type: Optional[str] = None
    size_bytes: Optional[int] = None
    created_at: Optional[datetime] = None


# ---------- Week 10: medical field folders ----------

class FieldUpdate(BaseModel):
    name: str = Field(min_length=1, max_length=80)
    description: Optional[str] = Field(default=None, max_length=255)

    @field_validator("name")
    @classmethod
    def _name(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("Name is required.")
        return value


class FolderSummary(FieldOut):
    doctor_count: int = 0
    prescription_count: int = 0
    lab_report_count: int = 0
    medicine_count: int = 0


class FolderMedicine(BaseModel):
    """A medicine inside a folder (from one of the folder's prescriptions)."""

    medicine_id: int
    name: str
    strength: Optional[str] = None
    form: str
    prescription_id: int
    prescription_status: str


class FolderDetail(BaseModel):
    field: FieldOut
    doctors: List[DoctorOut] = []
    prescriptions: List[PrescriptionBrief] = []
    lab_reports: List[LabReportOut] = []
    medicines: List[FolderMedicine] = []
