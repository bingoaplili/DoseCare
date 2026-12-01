"""The Napa (prescribed) / Ace (purchased) identity rule, tested on the pure logic."""
import unittest
from datetime import date, datetime

from app.services.brand_names import brand_changed, display_name, display_strength
from app.services.brand_timeline import active_name_on
from app.services.notification_plan import PlanMedicine, build_plan, label, notification_id


class Med:  # duck-typed like the Medicine model
    def __init__(self, name="Napa", strength="500 mg", purchased=None, purchased_strength=None):
        self.name, self.strength = name, strength
        self.purchased_brand_name, self.purchased_strength = purchased, purchased_strength


def plan_med(active="Ace", strength="500 mg", prescribed="Napa", status="active", **over):
    base = dict(
        medicine_id=7, active_name=active, active_strength=strength, prescribed_name=prescribed, dose_amount=1.0,
        form="tablet", start_date=date(2026, 11, 20), duration_days=5, repeat_days=None,
        slot_times={"night": "21:00"}, food_instruction={"night": "after_food"}, prescription_status=status,
    )
    base.update(over)
    return PlanMedicine(**base)


NOW = datetime(2026, 11, 22, 12, 0)  # inside the 20-24 Nov course


class ActiveNameTests(unittest.TestCase):
    def test_prescribed_is_kept_and_purchased_is_active(self):
        m = Med(purchased="Ace", purchased_strength="500 mg")
        self.assertEqual(m.name, "Napa")  # prescribed never overwritten
        self.assertEqual(display_name(m), "Ace")
        self.assertEqual(display_strength(m), "500 mg")
        self.assertTrue(brand_changed(m))

    def test_without_purchase_the_prescribed_name_is_active(self):
        m = Med()
        self.assertEqual(display_name(m), "Napa")
        self.assertFalse(brand_changed(m))


class NotificationPlanTests(unittest.TestCase):
    def test_both_notifications_use_ace_never_napa(self):
        items = build_plan([plan_med()], NOW)
        self.assertEqual({i.kind for i in items}, {"advance", "main"})
        for item in items:
            self.assertIn("Ace 500 mg", item.title + item.body)
            self.assertNotIn("Napa", item.title + item.body)
            self.assertEqual(item.prescribed_name, "Napa")  # reference only
        first_advance = next(i for i in items if i.kind == "advance")
        self.assertEqual(first_advance.body, "Your Ace 500 mg reminder is coming up in one hour.")
        self.assertEqual(first_advance.fire_at, datetime(2026, 11, 22, 20, 0))
        first_main = next(i for i in items if i.kind == "main")
        self.assertTrue(first_main.body.startswith("Time to take your Ace 500 mg."))
        self.assertEqual(first_main.fire_at, datetime(2026, 11, 22, 21, 0))

    def test_without_purchase_uses_prescribed_name(self):
        items = build_plan([plan_med(active="Napa")], NOW)
        self.assertTrue(all("Napa 500 mg" in i.body for i in items))

    def test_course_dates_are_respected(self):
        days = {i.dose_date for i in build_plan([plan_med()], NOW, horizon_days=14)}
        self.assertEqual(days, {date(2026, 11, 22), date(2026, 11, 23), date(2026, 11, 24)})  # course ends 24 Nov

    def test_past_times_are_skipped(self):
        late = datetime(2026, 11, 22, 20, 30)  # advance (20:00) already passed
        kinds = [i.kind for i in build_plan([plan_med()], late) if i.dose_date == date(2026, 11, 22)]
        self.assertEqual(kinds, ["main"])

    def test_drafts_and_completed_courses_do_not_notify(self):
        self.assertEqual(build_plan([plan_med(status="draft")], NOW), [])
        self.assertEqual(build_plan([plan_med(status="completed")], NOW), [])

    def test_weekday_filter(self):
        monday_only = plan_med(repeat_days=[0], duration_days=None)  # 23 Nov 2026 is a Monday
        self.assertEqual({i.dose_date for i in build_plan([monday_only], NOW, 6)}, {date(2026, 11, 23)})

    def test_ids_are_deterministic_unique_and_32bit(self):
        a, b = build_plan([plan_med()], NOW), build_plan([plan_med()], NOW)
        self.assertEqual([i.id for i in a], [i.id for i in b])
        self.assertEqual(len({i.id for i in a}), len(a))
        self.assertTrue(all(0 <= i.id <= 0x7FFFFFFF for i in a))
        self.assertEqual(notification_id(1, "night", date(2026, 1, 1), "main"), notification_id(1, "night", date(2026, 1, 1), "main"))

    def test_cap_keeps_the_earliest(self):
        many = build_plan([plan_med(duration_days=None, slot_times={"morning": "08:00", "afternoon": "14:00", "night": "21:00"},
                                    food_instruction={})], NOW, horizon_days=14, max_items=10)
        self.assertEqual(len(many), 10)
        self.assertEqual(many, sorted(many, key=lambda n: (n.fire_at, n.id)))

    def test_label_does_not_repeat_strength(self):
        self.assertEqual(label("Ace", "500 mg"), "Ace 500 mg")
        self.assertEqual(label("Ace 500 mg", "500 mg"), "Ace 500 mg")
        self.assertEqual(label("Ace", None), "Ace")


class BrandTimelineTests(unittest.TestCase):
    EVENTS = [
        ("prescribed", "Napa", date(2026, 11, 20)),
        ("purchased", "Ace", date(2026, 11, 21)),
        ("changed", "Fast Paracetamol", date(2026, 11, 24)),
    ]

    def test_history_is_not_relabelled_when_brand_changes_later(self):
        self.assertEqual(active_name_on("Napa", self.EVENTS, date(2026, 11, 20)), "Napa")  # before purchase
        self.assertEqual(active_name_on("Napa", self.EVENTS, date(2026, 11, 22)), "Ace")
        self.assertEqual(active_name_on("Napa", self.EVENTS, date(2026, 11, 24)), "Fast Paracetamol")

    def test_no_events_falls_back_to_prescribed(self):
        self.assertEqual(active_name_on("Napa", [], date(2026, 11, 22)), "Napa")

    def test_future_events_are_ignored(self):
        self.assertEqual(active_name_on("Napa", [("purchased", "Ace", date(2026, 12, 1))], date(2026, 11, 22)), "Napa")

    def test_switching_brand_changes_future_notifications_only(self):
        before = build_plan([plan_med(active="Ace")], NOW)
        after = build_plan([plan_med(active="Fast Paracetamol")], NOW)
        self.assertTrue(all("Ace" in i.body for i in before))
        self.assertTrue(all("Fast Paracetamol" in i.body and "Ace" not in i.body for i in after))


if __name__ == "__main__":
    unittest.main()
