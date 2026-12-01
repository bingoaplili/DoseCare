"""
SQLAlchemy models for Weeks 5 and 6 (Week 8 adds optional doctor columns): medical fields, doctors, prescriptions,
medicines and their schedules, stock, stock history and dose logs.

Every table has a user_id so each user only ever sees their own records.
Tables are created automatically at startup by Base.metadata.create_all();
the existing `users` table is not changed.
"""
from sqlalchemy import (
    JSON,
    Column,
    Date,
    DateTime,
    Float,
    ForeignKey,
    Integer,
    LargeBinary,
    String,
    Text,
    Time,
    UniqueConstraint,
)
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func

from ..database.database import Base


class MedicalField(Base):
    __tablename__ = "medical_fields"
    __table_args__ = (UniqueConstraint("user_id", "name", name="uq_medical_field_user_name"),)

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    name = Column(String(80), nullable=False)
    description = Column(String(255))
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class Doctor(Base):
    __tablename__ = "doctors"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    name = Column(String(120), nullable=False)
    field_id = Column(Integer, ForeignKey("medical_fields.id", ondelete="SET NULL"))
    hospital = Column(String(160))
    # Week 8 (Doctor Organiser) - all optional so existing rows stay valid.
    specialization = Column(String(120))
    phone = Column(String(40))
    email = Column(String(255))
    address = Column(String(255))
    notes = Column(Text)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    field = relationship("MedicalField")


class Prescription(Base):
    __tablename__ = "prescriptions"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    doctor_id = Column(Integer, ForeignKey("doctors.id", ondelete="SET NULL"))
    field_id = Column(Integer, ForeignKey("medical_fields.id", ondelete="SET NULL"))
    prescription_date = Column(Date, nullable=False)
    start_date = Column(Date, nullable=False)
    status = Column(String(20), nullable=False, default="active")  # draft | active | completed
    notes = Column(Text)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    doctor = relationship("Doctor")
    field = relationship("MedicalField")
    medicines = relationship(
        "Medicine",
        back_populates="prescription",
        cascade="all, delete-orphan",
        order_by="Medicine.id",
    )
    attachments = relationship(
        "PrescriptionAttachment",
        cascade="all, delete-orphan",
        passive_deletes=True,
        order_by="PrescriptionAttachment.id",
    )


class Medicine(Base):
    __tablename__ = "medicines"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    prescription_id = Column(
        Integer, ForeignKey("prescriptions.id", ondelete="CASCADE"), nullable=False, index=True
    )
    name = Column(String(120), nullable=False)
    strength = Column(String(60))
    form = Column(String(20), nullable=False, default="tablet")
    dose_amount = Column(Float, nullable=False, default=1)
    duration_days = Column(Integer)  # None = ongoing
    repeat_days = Column(String(20))  # "0,2,4" (Mon=0); None = every day
    pause_ranges = Column(JSON)  # [["2026-11-20","2026-11-23"],["2026-11-28",null]]; null end = still paused
    notes = Column(String(255))
    # Week 11. `name` / `strength` above are ALWAYS what the doctor prescribed and
    # are never overwritten. The brand the patient actually bought is kept apart.
    generic_id = Column(Integer, ForeignKey("drug_generics.id", ondelete="SET NULL"))
    prescribed_brand_id = Column(Integer, ForeignKey("drug_brands.id", ondelete="SET NULL"))
    prescribed_generic_name = Column(String(200))
    purchased_brand_id = Column(Integer, ForeignKey("drug_brands.id", ondelete="SET NULL"))
    purchased_brand_name = Column(String(120))
    purchased_strength = Column(String(60))
    created_at = Column(DateTime(timezone=True), server_default=func.now())

    prescription = relationship("Prescription", back_populates="medicines")
    schedules = relationship(
        "MedicineSchedule",
        back_populates="medicine",
        cascade="all, delete-orphan",
        order_by="MedicineSchedule.dose_time",
    )
    stock = relationship(
        "MedicineStock",
        back_populates="medicine",
        uselist=False,
        cascade="all, delete-orphan",
    )
    dose_logs = relationship("DoseLog", cascade="all, delete-orphan", passive_deletes=True)
    stock_movements = relationship("StockMovement", cascade="all, delete-orphan", passive_deletes=True)


class MedicineSchedule(Base):
    __tablename__ = "medicine_schedules"
    __table_args__ = (UniqueConstraint("medicine_id", "slot", name="uq_schedule_medicine_slot"),)

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    medicine_id = Column(Integer, ForeignKey("medicines.id", ondelete="CASCADE"), nullable=False, index=True)
    slot = Column(String(10), nullable=False)  # morning | afternoon | night
    dose_time = Column(Time, nullable=False)
    food_instruction = Column(String(12), nullable=False, default="any")

    medicine = relationship("Medicine", back_populates="schedules")


class MedicineStock(Base):
    __tablename__ = "medicine_stocks"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    medicine_id = Column(
        Integer, ForeignKey("medicines.id", ondelete="CASCADE"), nullable=False, unique=True
    )
    current_quantity = Column(Float, nullable=False, default=0)
    unit = Column(String(20), nullable=False, default="tablets")
    low_stock_threshold = Column(Float, nullable=False, default=5)
    remind_before_days = Column(Integer, nullable=False, default=3)
    expiry_date = Column(Date)
    snoozed_until = Column(Date)
    updated_at = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())

    medicine = relationship("Medicine", back_populates="stock")


class StockMovement(Base):
    """Stock history: one row for every change to a medicine's quantity."""

    __tablename__ = "stock_movements"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    medicine_id = Column(Integer, ForeignKey("medicines.id", ondelete="CASCADE"), nullable=False, index=True)
    change = Column(Float, nullable=False)  # + added, - used
    quantity_after = Column(Float, nullable=False)
    reason = Column(String(20), nullable=False)  # initial | refill | adjustment | dose | dose_undo
    note = Column(String(160))
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class DoseLog(Base):
    """One logged dose. status is taken | skipped | missed (Week 9).
    taken_at is the moment the user last set that status."""

    __tablename__ = "dose_logs"
    __table_args__ = (
        UniqueConstraint("medicine_id", "slot", "dose_date", name="uq_dose_medicine_slot_date"),
    )

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    medicine_id = Column(Integer, ForeignKey("medicines.id", ondelete="CASCADE"), nullable=False, index=True)
    slot = Column(String(10), nullable=False)
    dose_date = Column(Date, nullable=False, index=True)
    status = Column(String(10), nullable=False, default="taken")
    amount_deducted = Column(Float, nullable=False, default=0)
    taken_at = Column(DateTime(timezone=True), server_default=func.now())
