"""Database-level tests: prescribed vs purchased brand, pause/resume, re-timing.
Throw-away in-memory SQLite. Run: python -m unittest tests.test_medicine_flow_db  (needs the project's venv)."""
import os
import unittest
from datetime import date, datetime

os.environ.setdefault("JWT_SECRET_KEY", "test-only-secret")
os.environ["DATABASE_URL"] = "sqlite://"

from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database.database import Base
from app.models import drugs, family, medication, records, user  # noqa: F401
from app.models.drugs import MedicineBrandEvent
from app.models.user import User
from app.schemas.drugs import PurchasedBrandIn
from app.schemas.medication import MedicineIn, PrescriptionCreate, ReminderTimesIn
from app.services import brand_service, medication_service, reminder_edit_service, reminder_service
from app.services.errors import CareError

TODAY = date(2026, 11, 22)


class MedicineFlowTests(unittest.TestCase):
    def setUp(self):
        engine = create_engine("sqlite://", connect_args={"check_same_thread": False}, poolclass=StaticPool)
        Base.metadata.create_all(engine)
        self.db = sessionmaker(bind=engine)()
        self.user = User(full_name="Owner", email="owner@example.com", password_hash="x")
        self.db.add(self.user)
        self.db.commit()

    def tearDown(self):
        self.db.close()

    def create(self, **over):
        item = dict(name="Napa", strength="500 mg", frequency="twice_daily", purchased_brand_name="Ace", duration_days=5)
        item.update(over)
        rx = medication_service.create_prescription(
            self.db, self.user.id, PrescriptionCreate(start_date=TODAY, medicines=[MedicineIn(**item)]), TODAY
        )
        return rx.medicines[0]

    def test_review_screen_purchased_brand_is_stored_separately(self):
        m = self.create()
        self.assertEqual((m.name, m.strength), ("Napa", "500 mg"))  # prescribed: untouched
        self.assertEqual(m.purchased_brand_name, "Ace")
        events = [e.event for e in self.db.query(MedicineBrandEvent).order_by(MedicineBrandEvent.id)]
        self.assertEqual(events, ["prescribed", "purchased"])

    def test_without_a_purchased_brand_the_prescribed_name_is_active(self):
        m = self.create(purchased_brand_name=None)
        self.assertIsNone(m.purchased_brand_name)
        out = medication_service.medicine_out(m, m.prescription)
        self.assertEqual(out.display_name, "Napa")

    def test_changing_brand_keeps_history_and_never_compares(self):
        m = self.create()
        state = brand_service.change_purchased_brand(
            self.db, self.user.id, m.id, PurchasedBrandIn(brand_name="Totally Different Brand", strength="650 mg"), TODAY
        )  # no CareError, no 409: nothing is compared or approved
        self.assertEqual((state.prescribed_name, state.display_name), ("Napa", "Totally Different Brand"))
        history = [h.event for h in brand_service.history(self.db, self.user.id, m.id)]
        self.assertEqual(sorted(history), ["changed", "prescribed", "purchased"])
        self.assertFalse(hasattr(state, "warnings"))

    def test_notification_uses_purchased_brand(self):
        self.create()
        plan = reminder_service.build_user_plan(self.db, self.user.id, datetime(2026, 11, 22, 6, 0))
        self.assertTrue(plan.notifications)
        self.assertTrue(all("Ace 500 mg" in n.body and "Napa" not in n.body for n in plan.notifications))

    def test_four_times_daily_and_custom_slots_are_stored(self):
        self.assertEqual(len(self.create(frequency="four_times_daily").schedules), 4)
        m = self.create(name="Other", frequency="custom", custom_slots=["morning", "extra1"], times={"extra1": "23:15"})
        self.assertEqual(sorted(s.dose_time.strftime("%H:%M") for s in m.schedules), ["08:00", "23:15"])

    def test_pause_removes_notifications_and_resume_restores_them(self):
        m = self.create()
        now = datetime(2026, 11, 22, 6, 0)
        before = len(reminder_service.build_user_plan(self.db, self.user.id, now).notifications)
        out = reminder_edit_service.pause(self.db, self.user.id, m.id, TODAY)
        self.assertEqual(out.paused_since, TODAY)
        self.assertEqual(reminder_service.build_user_plan(self.db, self.user.id, now).notifications, [])
        reminder_edit_service.resume(self.db, self.user.id, m.id, TODAY)
        self.assertEqual(len(reminder_service.build_user_plan(self.db, self.user.id, now).notifications), before)

    def test_changing_times_updates_future_notifications(self):
        m = self.create()
        reminder_edit_service.set_times(self.db, self.user.id, m.id, ReminderTimesIn(times={"night": "22:00"}))
        plan = reminder_service.build_user_plan(self.db, self.user.id, datetime(2026, 11, 22, 6, 0))
        self.assertIn(datetime(2026, 11, 22, 22, 0), [n.fire_at for n in plan.notifications])
        with self.assertRaises(CareError):
            reminder_edit_service.set_times(self.db, self.user.id, m.id, ReminderTimesIn(times={"night": "08:00"}))  # clashes with morning

    def test_other_users_cannot_pause_my_medicine(self):
        m = self.create()
        other = User(full_name="Other", email="other@example.com", password_hash="x")
        self.db.add(other)
        self.db.commit()
        with self.assertRaises(CareError):
            reminder_edit_service.pause(self.db, other.id, m.id, TODAY)


if __name__ == "__main__":
    unittest.main()
