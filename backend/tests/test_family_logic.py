import unittest

from app.services.family_logic import (
    ACCEPTED, CANCELLED, OWNER, PENDING, REJECTED, REVOKED, VIEWER, FamilyRuleError, can_view, next_status,
    project_medicine, validate_permissions,
)

RAW = {
    "medicine_id": 7, "active_name": "Ace", "active_strength": "500 mg", "form": "tablet", "course_status": "active",
    "prescribed_name": "Napa", "prescribed_strength": "500 mg", "generic_name": "Paracetamol", "brand_changed": True,
    "dose_amount": 1.0, "duration_days": 5, "start_date": "2026-11-20", "end_date": "2026-11-24", "repeat_days": [],
    "reminder_times": [{"slot": "night", "time": "21:00"}], "notes": "with water", "food_instructions": {"night": "after_food"},
    "prescription_date": "2026-11-20", "doctor_name": "Dr X",
    "password_hash": "SHOULD-NEVER-LEAK", "owner_email": "owner@example.com",
}


class PermissionTests(unittest.TestCase):
    def test_medicines_base_group_always_included(self):
        self.assertEqual(validate_permissions(["schedule"]), ["medicines", "schedule"])
        self.assertEqual(validate_permissions(["medicines", "medicines"]), ["medicines"])

    def test_unknown_or_empty_rejected(self):
        for bad in (["everything"], []):
            with self.assertRaises(FamilyRuleError):
                validate_permissions(bad)


class StateMachineTests(unittest.TestCase):
    def test_happy_path(self):
        self.assertEqual(next_status(PENDING, "accept", VIEWER), ACCEPTED)
        self.assertEqual(next_status(ACCEPTED, "revoke", OWNER), REVOKED)
        self.assertEqual(next_status(ACCEPTED, "leave", VIEWER), REVOKED)
        self.assertEqual(next_status(PENDING, "reject", VIEWER), REJECTED)
        self.assertEqual(next_status(PENDING, "cancel", OWNER), CANCELLED)

    def test_wrong_actor_is_refused(self):
        with self.assertRaises(FamilyRuleError):
            next_status(PENDING, "accept", OWNER)  # the owner cannot accept their own invitation
        with self.assertRaises(FamilyRuleError):
            next_status(ACCEPTED, "revoke", VIEWER)  # a viewer uses 'leave', and cannot revoke on the owner's behalf

    def test_dead_states_cannot_be_revived(self):
        for status in (REJECTED, CANCELLED, REVOKED):
            for action, actor in (("accept", VIEWER), ("revoke", OWNER), ("leave", VIEWER), ("cancel", OWNER)):
                with self.assertRaises(FamilyRuleError):
                    next_status(status, action, actor)

    def test_only_accepted_shares_can_view(self):
        self.assertTrue(can_view(ACCEPTED))
        for status in (PENDING, REJECTED, CANCELLED, REVOKED):
            self.assertFalse(can_view(status))


class ProjectionTests(unittest.TestCase):
    def test_full_permissions_show_both_names_and_never_secrets(self):
        view = project_medicine(RAW, ["medicines", "prescribed", "schedule", "instructions", "prescriptions"])
        self.assertEqual((view["active_name"], view["prescribed_name"]), ("Ace", "Napa"))
        self.assertNotIn("password_hash", view)
        self.assertNotIn("owner_email", view)

    def test_each_group_is_independent(self):
        base = project_medicine(RAW, ["medicines"])
        self.assertEqual(set(base), {"medicine_id", "active_name", "active_strength", "form", "course_status"})
        self.assertNotIn("prescribed_name", base)
        self.assertNotIn("dose_amount", base)
        self.assertNotIn("notes", base)
        self.assertNotIn("doctor_name", base)
        self.assertIn("dose_amount", project_medicine(RAW, ["medicines", "schedule"]))
        self.assertNotIn("reminder_times", project_medicine(RAW, ["medicines", "instructions"]))

    def test_no_permissions_shows_nothing(self):
        self.assertEqual(project_medicine(RAW, []), {})


if __name__ == "__main__":
    unittest.main()
