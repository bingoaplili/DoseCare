"""Builds the notification plan for a user from their active prescriptions."""
from datetime import datetime
from typing import List

from sqlalchemy.orm import Session, joinedload, selectinload

from ..models.medication import Medicine
from ..schemas.reminders import NotificationPlanOut, PlannedNotificationOut
from .brand_names import display_name, display_strength
from .medication_service import parse_repeat_days
from .pause_logic import parse_ranges
from .notification_plan import DEFAULT_HORIZON_DAYS, PlanMedicine, build_plan


def build_user_plan(db: Session, user_id: int, now: datetime, horizon_days: int = DEFAULT_HORIZON_DAYS) -> NotificationPlanOut:
    medicines = (
        db.query(Medicine)
        .options(selectinload(Medicine.schedules), joinedload(Medicine.prescription))
        .filter(Medicine.user_id == user_id)
        .all()
    )
    plan_inputs: List[PlanMedicine] = []
    for medicine in medicines:
        if not medicine.schedules:
            continue
        plan_inputs.append(
            PlanMedicine(
                medicine_id=medicine.id,
                active_name=display_name(medicine),
                active_strength=display_strength(medicine),
                prescribed_name=medicine.name,
                dose_amount=medicine.dose_amount,
                form=medicine.form,
                start_date=medicine.prescription.start_date,
                duration_days=medicine.duration_days,
                repeat_days=parse_repeat_days(medicine.repeat_days) or None,
                slot_times={s.slot: s.dose_time.strftime("%H:%M") for s in medicine.schedules},
                food_instruction={s.slot: s.food_instruction for s in medicine.schedules},
                prescription_status=medicine.prescription.status,
                prescription_id=medicine.prescription_id,
                paused=parse_ranges(medicine.pause_ranges),
            )
        )
    planned = build_plan(plan_inputs, now, horizon_days)
    return NotificationPlanOut(
        generated_at=now,
        horizon_days=horizon_days,
        notifications=[PlannedNotificationOut(**n.__dict__) for n in planned],
    )
