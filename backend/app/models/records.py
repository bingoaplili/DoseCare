"""
SQLAlchemy models for Weeks 7-9: the medicine information library, doctor
appointments (visit history), prescription photo attachments and lab reports.

Every table has a user_id so each user only sees their own records. File
contents are stored in the database (BYTEA) in a `deferred` column, so
listing records never loads the file bytes.
"""
from sqlalchemy import (
    Boolean,
    Column,
    Date,
    DateTime,
    ForeignKey,
    Integer,
    LargeBinary,
    String,
    Text,
    Time,
)
from sqlalchemy.orm import deferred, relationship
from sqlalchemy.sql import func

from ..database.database import Base


class MedicineInfo(Base):
    """A reference entry in the user's medicine library (Week 7)."""

    __tablename__ = "medicine_infos"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    name = Column(String(120), nullable=False, index=True)
    dosage = Column(String(80))
    form = Column(String(20), nullable=False, default="tablet")
    category = Column(String(60))
    notes = Column(Text)
    doctor_id = Column(Integer, ForeignKey("doctors.id", ondelete="SET NULL"))
    prescription_id = Column(Integer, ForeignKey("prescriptions.id", ondelete="SET NULL"))
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

    doctor = relationship("Doctor")
    prescription = relationship("Prescription")


class Appointment(Base):
    """A doctor visit (Week 8 appointment history)."""

    __tablename__ = "appointments"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    doctor_id = Column(Integer, ForeignKey("doctors.id", ondelete="CASCADE"), nullable=False, index=True)
    visit_date = Column(Date, nullable=False)
    reason = Column(String(160))  # the purpose of the appointment
    notes = Column(Text)
    # Week 11: scheduling, follow-ups and reminders (all optional)
    visit_time = Column(Time)
    clinic = Column(String(160))
    location = Column(String(255))
    status = Column(String(12), nullable=False, default="scheduled")  # scheduled | completed | cancelled
    follow_up_date = Column(Date)
    follow_up_time = Column(Time)
    parent_id = Column(Integer, ForeignKey("appointments.id", ondelete="SET NULL"))
    remind_day_before = Column(Boolean, nullable=False, default=True)
    remind_on_day = Column(Boolean, nullable=False, default=True)
    custom_reminder_at = Column(DateTime)  # local wall-clock time the user chose
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class PrescriptionAttachment(Base):
    """A photo (or PDF) attached to a prescription (Week 8)."""

    __tablename__ = "prescription_attachments"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    prescription_id = Column(
        Integer, ForeignKey("prescriptions.id", ondelete="CASCADE"), nullable=False, index=True
    )
    filename = Column(String(200), nullable=False)
    content_type = Column(String(60), nullable=False)
    size_bytes = Column(Integer, nullable=False)
    data = deferred(Column(LargeBinary, nullable=False))
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class LabReport(Base):
    """A lab report or medical document, optionally with a file (Week 9)."""

    __tablename__ = "lab_reports"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    field_id = Column(Integer, ForeignKey("medical_fields.id", ondelete="SET NULL"), index=True)
    title = Column(String(160), nullable=False)
    report_type = Column(String(60))
    report_date = Column(Date, nullable=False)
    notes = Column(Text)
    filename = Column(String(200))
    content_type = Column(String(60))
    size_bytes = Column(Integer)
    data = deferred(Column(LargeBinary))
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    field = relationship("MedicalField")
