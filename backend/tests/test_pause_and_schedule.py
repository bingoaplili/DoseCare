import unittest
from datetime import date, datetime, time

from app.services.adherence_logic import MedPlan, expand_doses
from app.services.notification_plan import PlanMedicine, build_plan
from app.services.pause_logic import is_paused_on, parse_ranges, pause, paused_since, resume, serialize_ranges
from app.services.schedule_logic import ScheduleError, generate_schedule

D = date


class ScheduleTests(unittest.TestCase):
    def test_four_times_daily(self):
        plans = generate_schedule("four_times_daily")
        self.assertEqual([p.dose_time for p in plans], [time(8), time(13), time(17), time(21)])
        self.assertEqual(len(plans), 4)

    def test_existing_presets_unchanged(self):
        self.assertEqual([(p.slot, p.dose_time) for p in generate_schedule("twice_daily")], [("morning", time(8)), ("night", time(21))])
        self.assertEqual(len(generate_schedule("three_times_daily")), 3)

    def test_custom_times_at_any_hour(self):
        plans = generate_schedule("custom", ["morning", "extra1", "extra2"], {"extra1": "06:30", "extra2": "23:15", "morning": "10:00"})
        self.assertEqual([p.dose_time for p in plans], [time(6, 30), time(10), time(23, 15)])

    def test_old_windows_still_apply_to_the_original_slots(self):
        with self.assertRaises(ScheduleError):
            generate_schedule("custom", ["morning"], {"morning": "15:00"})

    def test_same_time_twice_is_refused(self):
        with self.assertRaises(ScheduleError):
            generate_schedule("custom", ["extra1", "extra2"], {"extra1": "09:00", "extra2": "09:00"})


class PauseTests(unittest.TestCase):
    def test_pause_then_resume(self):
        r = pause([], D(2026, 11, 20))
        self.assertEqual(paused_since(r), D(2026, 11, 20))
        self.assertTrue(is_paused_on(D(2026, 11, 25), r))
        r = resume(r, D(2026, 11, 24))
        self.assertEqual(r, [(D(2026, 11, 20), D(2026, 11, 23))])
        self.assertTrue(is_paused_on(D(2026, 11, 23), r))
        self.assertFalse(is_paused_on(D(2026, 11, 24), r))
        self.assertIsNone(paused_since(r))

    def test_pause_and_resume_same_day_leaves_no_trace(self):
        self.assertEqual(resume(pause([], D(2026, 11, 24)), D(2026, 11, 24)), [])

    def test_pausing_twice_is_harmless_and_json_round_trips(self):
        r = pause(pause([], D(2026, 11, 20)), D(2026, 11, 22))
        self.assertEqual(r, [(D(2026, 11, 20), None)])
        self.assertEqual(parse_ranges(serialize_ranges(r)), r)
        self.assertEqual(parse_ranges(None), [])
        self.assertEqual(parse_ranges([["bad"]]), [])


class AdherenceWithPauseTests(unittest.TestCase):
    def plan(self, paused=()):
        return MedPlan(1, "Napa", D(2026, 11, 20), None, None, {"morning": "08:00"}, auto_missed_from=D(2026, 11, 20), paused=paused)

    def test_paused_days_are_not_missed_but_recorded_doses_stay(self):
        class Log:  # LogInfo-like
            status, acted_at, log_id = "taken", None, 5

        from app.services.adherence_logic import LogInfo
        logs = {(1, "morning", D(2026, 11, 22)): LogInfo("taken", 5, None)}
        entries = expand_doses([self.plan(paused=[(D(2026, 11, 21), D(2026, 11, 23))])], logs, D(2026, 11, 20), D(2026, 11, 25), D(2026, 11, 25))
        days = {e.dose_date: e.status for e in entries}
        self.assertEqual(days[D(2026, 11, 20)], "missed")
        self.assertNotIn(D(2026, 11, 21), days)      # paused: not missed
        self.assertEqual(days[D(2026, 11, 22)], "taken")  # recorded while paused: kept
        self.assertNotIn(D(2026, 11, 23), days)
        self.assertEqual(days[D(2026, 11, 24)], "missed")  # resumed: counted again

    def test_without_pause_nothing_changes(self):
        entries = expand_doses([self.plan()], {}, D(2026, 11, 20), D(2026, 11, 22), D(2026, 11, 25))
        self.assertEqual(len(entries), 3)


class NotificationsWithPauseTests(unittest.TestCase):
    def test_paused_days_produce_no_notifications(self):
        med = PlanMedicine(7, "Ace", "500 mg", "Napa", 1.0, "tablet", D(2026, 11, 20), None, None, {"night": "21:00"}, {}, "active", 1,
                           paused=[(D(2026, 11, 23), None)])
        days = {n.dose_date for n in build_plan([med], datetime(2026, 11, 22, 12, 0), 4)}
        self.assertEqual(days, {D(2026, 11, 22)})

    def test_four_times_daily_notifies_each_dose(self):
        slots = {p.slot: p.dose_time.strftime("%H:%M") for p in generate_schedule("four_times_daily")}
        med = PlanMedicine(7, "Ace", "500 mg", "Napa", 1.0, "tablet", D(2026, 11, 20), 5, None, slots, {}, "active", 1)
        mains = [n for n in build_plan([med], datetime(2026, 11, 22, 0, 30), 0) if n.kind == "main"]
        self.assertEqual(len(mains), 4)
        self.assertTrue(all("Ace 500 mg" in n.body for n in mains))


if __name__ == "__main__":
    unittest.main()
