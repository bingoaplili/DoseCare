"""
Family sharing rules (pure functions, no database).

* One row = one share. Lifecycle: pending -> accepted | rejected | cancelled; accepted -> revoked.
* The OWNER chooses which groups of information the family member may see.
* A projection function builds what the viewer receives from an explicit allow-list of
  fields per permission, so a field that is not listed can never leak.
* Nothing here (or in the family routes) can modify the owner's data: sharing is read-only.
"""
from typing import Any, Dict, Iterable, List, Set

PERM_MEDICINES = "medicines"      # active (purchased, or prescribed if none) name, strength, form
PERM_PRESCRIBED = "prescribed"    # the doctor's original medicine name, strength and generic name
PERM_SCHEDULE = "schedule"        # dose, course dates, weekdays and reminder times
PERM_INSTRUCTIONS = "instructions"  # notes and before/after-food instructions
PERM_ADHERENCE = "adherence"      # taken / skipped / missed history
PERM_PRESCRIPTIONS = "prescriptions"  # prescription date and doctor name (never the photos)

ALL_PERMISSIONS = (PERM_MEDICINES, PERM_PRESCRIBED, PERM_SCHEDULE, PERM_INSTRUCTIONS, PERM_ADHERENCE, PERM_PRESCRIPTIONS)

PENDING, ACCEPTED, REJECTED, CANCELLED, REVOKED = "pending", "accepted", "rejected", "cancelled", "revoked"
ACTIVE_STATUSES = (PENDING, ACCEPTED)  # at most one of these per (owner, invitee)

OWNER, VIEWER = "owner", "viewer"
# (current status, action) -> (who may do it, new status)
_TRANSITIONS = {
    (PENDING, "accept"): (VIEWER, ACCEPTED),
    (PENDING, "reject"): (VIEWER, REJECTED),
    (PENDING, "cancel"): (OWNER, CANCELLED),
    (ACCEPTED, "revoke"): (OWNER, REVOKED),
    (ACCEPTED, "leave"): (VIEWER, REVOKED),
}


class FamilyRuleError(ValueError):
    """Message is safe to show to the user."""


def validate_permissions(requested: Iterable[str]) -> List[str]:
    chosen = list(dict.fromkeys(requested))
    unknown = [p for p in chosen if p not in ALL_PERMISSIONS]
    if unknown:
        raise FamilyRuleError(f"Unknown sharing option: {unknown[0]}.")
    if not chosen:
        raise FamilyRuleError("Choose at least one thing to share.")
    if PERM_MEDICINES not in chosen:
        chosen.insert(0, PERM_MEDICINES)  # every other group describes a medicine, so the base group is always included
    return chosen


def next_status(status: str, action: str, actor: str) -> str:
    rule = _TRANSITIONS.get((status, action))
    if rule is None:
        raise FamilyRuleError("That action is not possible for this invitation right now.")
    required_actor, new_status = rule
    if actor != required_actor:
        raise FamilyRuleError("You are not allowed to do that.")
    return new_status


def can_view(status: str) -> bool:
    return status == ACCEPTED  # revoked / pending / rejected / cancelled = no access


_FIELDS: Dict[str, Set[str]] = {
    PERM_MEDICINES: {"medicine_id", "active_name", "active_strength", "form", "course_status"},
    PERM_PRESCRIBED: {"prescribed_name", "prescribed_strength", "generic_name", "brand_changed"},
    PERM_SCHEDULE: {"dose_amount", "duration_days", "start_date", "end_date", "repeat_days", "reminder_times"},
    PERM_INSTRUCTIONS: {"notes", "food_instructions"},
    PERM_PRESCRIPTIONS: {"prescription_date", "doctor_name"},
}


def project_medicine(raw: Dict[str, Any], permissions: Iterable[str]) -> Dict[str, Any]:
    """Only fields allowed by the owner's permissions; unknown keys are dropped."""
    allowed: Set[str] = set()
    for perm in permissions:
        allowed |= _FIELDS.get(perm, set())
    return {key: value for key, value in raw.items() if key in allowed}
