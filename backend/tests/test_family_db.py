"""Database-level tests for family sharing and the Napa/Ace identity rule.
Throw-away in-memory SQLite. Run: python -m unittest tests.test_family_db  (needs the project's venv)."""
import os
import unittest
from datetime import date, datetime, time

os.environ.setdefault("JWT_SECRET_KEY", "test-only-secret")
os.environ["DATABASE_URL"] = "sqlite://"

from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database.database import Base
from app.models import drugs, family, medication, records, user  # noqa: F401
from app.models.drugs import MedicineBrandEvent
from app.models.family import FamilyAccessLog
from app.models.medication import DoseLog, Medicine, MedicineSchedule, Prescription
from app.models.user import User
from app.services import family_service, reminder_service
from app.services.errors import CareError

FULL = ["medicines", "prescribed", "schedule", "instructions", "adherence"]


class FamilyDbTests(unittest.TestCase):
    def setUp(self):
        engine = create_engine("sqlite://", connect_args={"check_same_thread": False}, poolclass=StaticPool)
        Base.metadata.create_all(engine)
        self.db = sessionmaker(bind=engine)()
        self.owner = self.user("Owner", "owner@example.com")
        self.viewer = self.user("Viewer", "viewer@example.com")
        self.stranger = self.user("Stranger", "stranger@example.com")
        self.medicine = self.make_medicine(self.owner)

    def tearDown(self):
        self.db.close()

    def user(self, name, email):
        u = User(full_name=name, email=email, password_hash="x")
        self.db.add(u)
        self.db.commit()
        return u

    def make_medicine(self, owner, status="active", name="Napa", purchased="Ace"):
        rx = Prescription(user_id=owner.id, prescription_date=date(2026, 11, 20), start_date=date(2026, 11, 20), status=status)
        self.db.add(rx)
        self.db.flush()
        m = Medicine(user_id=owner.id, prescription_id=rx.id, name=name, strength="500 mg", form="tablet", dose_amount=1,
                     duration_days=5, purchased_brand_name=purchased, purchased_strength="500 mg" if purchased else None)
        self.db.add(m)
        self.db.flush()
        self.db.add(MedicineSchedule(user_id=owner.id, medicine_id=m.id, slot="night", dose_time=time(21, 0), food_instruction="after_food"))
        self.db.commit()
        return m

    def accepted_share(self, permissions=FULL):
        share = family_service.invite(self.db, self.owner, "Viewer@Example.com", permissions)
        family_service.accept(self.db, share.id, self.viewer)
        return share.id

    # ---- invitations ----
    def test_invite_accept_flow_and_duplicates(self):
        share = family_service.invite(self.db, self.owner, "viewer@example.com", FULL)
        self.assertEqual(share.status, "pending")
        self.assertEqual(len(family_service.received_pending(self.db, self.viewer)), 1)
        self.assertEqual(family_service.received_pending(self.db, self.stranger), [])
        with self.assertRaises(CareError) as dup:
            family_service.invite(self.db, self.owner, "viewer@example.com", FULL)
        self.assertEqual(dup.exception.status_code, 409)
        with self.assertRaises(CareError):
            family_service.invite(self.db, self.owner, "owner@example.com", FULL)  # self
        self.assertEqual(family_service.accept(self.db, share.id, self.viewer).status, "accepted")

    def test_only_the_invited_account_can_respond(self):
        share = family_service.invite(self.db, self.owner, "viewer@example.com", FULL)
        for who in (self.stranger, self.owner):
            with self.assertRaises(CareError) as err:
                family_service.accept(self.db, share.id, who)
            self.assertEqual(err.exception.status_code, 404)

    def test_rejected_invitation_gives_no_access_and_can_be_reissued(self):
        share = family_service.invite(self.db, self.owner, "viewer@example.com", FULL)
        family_service.reject(self.db, share.id, self.viewer)
        with self.assertRaises(CareError):
            family_service.shared_medicines(self.db, share.id, self.viewer)  # viewer_id never set -> not found
        family_service.invite(self.db, self.owner, "viewer@example.com", FULL)  # allowed again

    # ---- identity rule in the family view ----
    def test_family_sees_ace_as_active_and_napa_as_prescribed(self):
        view = family_service.shared_medicines(self.db, self.accepted_share(), self.viewer)
        med = view.medicines[0]
        self.assertEqual((med["active_name"], med["prescribed_name"]), ("Ace", "Napa"))
        self.assertTrue(view.read_only)

    def test_prescribed_name_hidden_without_permission(self):
        share_id = self.accepted_share(["medicines", "schedule"])
        med = family_service.shared_medicines(self.db, share_id, self.viewer).medicines[0]
        self.assertEqual(med["active_name"], "Ace")
        self.assertNotIn("prescribed_name", med)
        self.assertNotIn("notes", med)

    def test_drafts_are_never_shared(self):
        self.make_medicine(self.owner, status="draft", name="Draftol", purchased=None)
        meds = family_service.shared_medicines(self.db, self.accepted_share(), self.viewer).medicines
        self.assertEqual([m["active_name"] for m in meds], ["Ace"])

    def test_another_users_share_is_invisible(self):
        share_id = self.accepted_share()
        with self.assertRaises(CareError) as err:
            family_service.shared_medicines(self.db, share_id, self.stranger)
        self.assertEqual(err.exception.status_code, 404)

    # ---- revocation ----
    def test_revoked_access_stops_immediately_and_is_logged(self):
        share_id = self.accepted_share()
        family_service.shared_medicines(self.db, share_id, self.viewer)
        family_service.end_share(self.db, share_id, self.owner)
        with self.assertRaises(CareError) as err:
            family_service.shared_medicines(self.db, share_id, self.viewer)
        self.assertEqual(err.exception.status_code, 403)
        actions = [a.action for a in self.db.query(FamilyAccessLog).order_by(FamilyAccessLog.id)]
        self.assertEqual(actions, ["invited", "accepted", "viewed_medicines", "revoked", "denied"])

    def test_viewer_cannot_revoke_for_the_owner_via_someone_elses_share(self):
        share_id = self.accepted_share()
        with self.assertRaises(CareError):
            family_service.end_share(self.db, share_id, self.stranger)

    # ---- adherence uses the brand that was active on the dose date ----
    def test_adherence_history_shows_ace_and_survives_a_later_brand_change(self):
        self.db.add(MedicineBrandEvent(user_id=self.owner.id, medicine_id=self.medicine.id, event="purchased",
                                       brand_name="Ace", created_at=datetime(2026, 11, 21, 9, 0)))
        self.db.add(DoseLog(user_id=self.owner.id, medicine_id=self.medicine.id, slot="night", dose_date=date(2026, 11, 22), status="taken"))
        self.db.commit()
        share_id = self.accepted_share()
        doses = family_service.shared_adherence(self.db, share_id, self.viewer, 14, date(2026, 11, 25)).doses
        taken = [d for d in doses if d.dose_date == date(2026, 11, 22)][0]
        self.assertEqual((taken.medicine_name, taken.status), ("Ace", "taken"))
        # the owner later switches brand: the old dose keeps its old name
        self.medicine.purchased_brand_name = "Fast Paracetamol"
        self.db.add(MedicineBrandEvent(user_id=self.owner.id, medicine_id=self.medicine.id, event="changed",
                                       brand_name="Fast Paracetamol", created_at=datetime(2026, 11, 24, 9, 0)))
        self.db.commit()
        doses = family_service.shared_adherence(self.db, share_id, self.viewer, 14, date(2026, 11, 25)).doses
        self.assertEqual([d.medicine_name for d in doses if d.dose_date == date(2026, 11, 22)], ["Ace"])

    def test_adherence_requires_its_own_permission(self):
        share_id = self.accepted_share(["medicines"])
        with self.assertRaises(CareError) as err:
            family_service.shared_adherence(self.db, share_id, self.viewer, 7, date(2026, 11, 25))
        self.assertEqual(err.exception.status_code, 403)

    # ---- notification plan from the database ----
    def test_notification_plan_from_db_uses_ace(self):
        plan = reminder_service.build_user_plan(self.db, self.owner.id, datetime(2026, 11, 22, 12, 0))
        self.assertTrue(plan.notifications)
        for n in plan.notifications:
            self.assertIn("Ace 500 mg", n.body)
            self.assertNotIn("Napa", n.body)
            self.assertEqual(n.prescribed_name, "Napa")

    # ---- the stored prescribed medicine is untouched ----
    def test_prescribed_medicine_is_never_overwritten(self):
        self.assertEqual((self.medicine.name, self.medicine.strength), ("Napa", "500 mg"))
        self.assertEqual(self.medicine.purchased_brand_name, "Ace")

    def test_family_routes_are_read_only(self):
        from app.routes.family import router
        for route in router.routes:
            if route.path.startswith("/family/shared"):
                self.assertEqual(route.methods, {"GET"}, route.path)


if __name__ == "__main__":
    unittest.main()
