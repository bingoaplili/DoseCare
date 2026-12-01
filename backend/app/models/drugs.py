"""
Medicine reference database (Week 11): generics, their ingredients and brands.

These tables are shared reference data (no user_id). Each user's own
medicines keep their *prescribed* name untouched and link to this data by id.
"""
from sqlalchemy import Boolean, Column, DateTime, Float, ForeignKey, Integer, String, UniqueConstraint
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func

from ..database.database import Base


class DrugGeneric(Base):
    """A generic product: ingredient(s) + strength(s) + dosage form + route."""

    __tablename__ = "drug_generics"

    id = Column(Integer, primary_key=True, index=True)
    name = Column(String(200), nullable=False, index=True)  # "Paracetamol" / "Paracetamol + Caffeine"
    composition_key = Column(String(400), nullable=False, unique=True)
    dosage_form = Column(String(30))
    route = Column(String(30))
    is_combination = Column(Boolean, nullable=False, default=False)
    source = Column(String(160))
    verified = Column(Boolean, nullable=False, default=False)

    ingredients = relationship(
        "DrugGenericIngredient", cascade="all, delete-orphan", order_by="DrugGenericIngredient.id", lazy="selectin"
    )
    brands = relationship("DrugBrand", back_populates="generic", cascade="all, delete-orphan", passive_deletes=True)


class DrugGenericIngredient(Base):
    __tablename__ = "drug_generic_ingredients"

    id = Column(Integer, primary_key=True)
    generic_id = Column(Integer, ForeignKey("drug_generics.id", ondelete="CASCADE"), nullable=False, index=True)
    ingredient = Column(String(120), nullable=False)
    strength_value = Column(Float)
    strength_unit = Column(String(12))


class DrugBrand(Base):
    __tablename__ = "drug_brands"
    __table_args__ = (UniqueConstraint("brand_name", "generic_id", name="uq_brand_generic"),)

    id = Column(Integer, primary_key=True, index=True)
    brand_name = Column(String(120), nullable=False, index=True)
    generic_id = Column(Integer, ForeignKey("drug_generics.id", ondelete="CASCADE"), nullable=False, index=True)
    manufacturer = Column(String(160))
    strength_label = Column(String(80))
    source = Column(String(160))
    verified = Column(Boolean, nullable=False, default=False)

    generic = relationship("DrugGeneric", back_populates="brands", lazy="joined")


class MedicineBrandEvent(Base):
    """History of what was prescribed and which brand the patient actually uses."""

    __tablename__ = "medicine_brand_history"

    id = Column(Integer, primary_key=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    medicine_id = Column(Integer, ForeignKey("medicines.id", ondelete="CASCADE"), nullable=False, index=True)
    event = Column(String(20), nullable=False)  # prescribed | purchased | changed
    brand_id = Column(Integer, ForeignKey("drug_brands.id", ondelete="SET NULL"))
    brand_name = Column(String(120), nullable=False)
    strength = Column(String(60))
    generic_name = Column(String(200))
    note = Column(String(255))
    mismatch_confirmed = Column(Boolean, nullable=False, default=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
