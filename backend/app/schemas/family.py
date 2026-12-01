"""Request/response shapes for family sharing (read-only for the viewer)."""
from datetime import date, datetime
from typing import Any, Dict, List, Optional

from pydantic import BaseModel, ConfigDict, EmailStr, Field


class InviteIn(BaseModel):
    email: EmailStr
    permissions: List[str] = Field(min_length=1, max_length=10)


class PermissionsIn(BaseModel):
    permissions: List[str] = Field(min_length=1, max_length=10)


class ShareOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    status: str
    permissions: List[str]
    created_at: Optional[datetime] = None
    responded_at: Optional[datetime] = None
    invitee_email: Optional[str] = None  # shown to the owner only
    owner_name: Optional[str] = None  # shown to the family member
    viewer_name: Optional[str] = None  # shown to the owner once accepted


class FamilyMedicineOut(BaseModel):
    """Only the fields the owner agreed to share are filled; everything else is absent."""
    model_config = ConfigDict(extra="allow")
    medicine_id: Optional[int] = None
    active_name: Optional[str] = None
    active_strength: Optional[str] = None
    form: Optional[str] = None
    course_status: Optional[str] = None


class SharedMedicinesOut(BaseModel):
    share_id: int
    owner_name: str
    permissions: List[str]
    medicines: List[Dict[str, Any]]
    read_only: bool = True


class SharedDoseOut(BaseModel):
    medicine_id: int
    medicine_name: str  # the brand that was active on that date
    slot: str
    dose_date: date
    scheduled_time: str
    status: str
    acted_at: Optional[datetime] = None


class SharedAdherenceOut(BaseModel):
    share_id: int
    owner_name: str
    start: date
    end: date
    doses: List[SharedDoseOut]
    read_only: bool = True
