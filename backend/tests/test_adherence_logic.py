import unittest
from datetime import date

from app.services.adherence_logic import (
    LogInfo, MedPlan, current_streak, expand_doses, group_by_day, group_by_month,
    group_by_week, months_back, tally, week_start,
)

TODAY = date(2026, 11, 5)  # Thursday


def plan(**kw):
    base = dict(
        medicine_id=1, name="Metformin", start_date=date(2026, 11, 1), duration_days=None,
        repeat_days=None, slot_times={"morning": "08:00", "night": "21:00"},
        auto_missed_from=date(2026, 11, 1),
    )
    base.update(kw)
    return MedPlan(**base)


class ExpandTests(unittest.TestCase):
    def test_unlogged_past_doses_are_missed_and_today_is_pending(self):
        entries = expand_doses([plan()], {}, date(2026, 11, 1), TODAY, TODAY)
        # Nov 1-4 = 4 days x 2 slots auto-missed; today's 2 doses are pending.
        self.assertEqual(len(entries), 8)
        self.assertTrue(all(e.status == "missed" and not e.logged for e in entries))

    def test_logged_doses_use_their_status_including_today(self):
        logs = {
            (1, "morning", date(2026, 11, 4)): LogInfo("taken", 10),
            (1, "night", date(2026, 11, 4)): LogInfo("skipped", 11),
            (1, "morning", TODAY): LogInfo("taken", 12),
        }
        entries = expand_doses([plan()], logs, date(2026, 11, 4), TODAY, TODAY)
        c = tally(entries)
        self.assertEqual((c.taken, c.skipped, c.missed), (2, 1, 0))
        self.assertEqual(c.scheduled, 3)
        self.assertEqual(c.percent, 66.7)

    def test_no_data_gives_none_not_zero(self):
        self.assertIsNone(tally([]).percent)

    def test_completed_prescription_never_auto_misses(self):
        entries = expand_doses([plan(auto_missed_from=None)], {}, date(2026, 11, 1), TODAY, TODAY)
        self.assertEqual(entries, [])

    def test_back_dated_prescription_not_punished(self):
        p = plan(start_date=date(2026, 10, 1), auto_missed_from=date(2026, 11, 4))
        entries = expand_doses([p], {}, date(2026, 10, 1), TODAY, TODAY)
        self.assertEqual({e.dose_date for e in entries}, {date(2026, 11, 4)})

    def test_course_end_and_repeat_days_respected(self):
        p = plan(duration_days=2, repeat_days=[0, 1, 2, 3, 4, 5, 6])  # Nov 1-2 only
        entries = expand_doses([p], {}, date(2026, 11, 1), TODAY, TODAY)
        self.assertEqual({e.dose_date for e in entries}, {date(2026, 11, 1), date(2026, 11, 2)})
        weekdays_only = plan(repeat_days=[0])  # Mondays: Nov 2
        entries = expand_doses([weekdays_only], {}, date(2026, 11, 1), TODAY, TODAY)
        self.assertEqual({e.dose_date for e in entries}, {date(2026, 11, 2)})

    def test_future_days_ignored(self):
        entries = expand_doses([plan()], {}, date(2026, 11, 6), date(2026, 11, 30), TODAY)
        self.assertEqual(entries, [])


class GroupingTests(unittest.TestCase):
    def setUp(self):
        logs = {(1, "morning", date(2026, 11, 3)): LogInfo("taken", 1),
                (1, "night", date(2026, 11, 3)): LogInfo("taken", 2)}
        self.entries = expand_doses([plan()], logs, date(2026, 10, 25), TODAY, TODAY)

    def test_week_start_is_monday(self):
        self.assertEqual(week_start(TODAY), date(2026, 11, 2))

    def test_groups_add_up(self):
        total = tally(self.entries).scheduled
        self.assertEqual(sum(c.scheduled for c in group_by_day(self.entries).values()), total)
        self.assertEqual(sum(c.scheduled for c in group_by_week(self.entries).values()), total)
        self.assertEqual(sum(c.scheduled for c in group_by_month(self.entries).values()), total)

    def test_months_back_wraps_year(self):
        self.assertEqual(months_back(date(2026, 2, 10), 3),
                         [date(2025, 12, 1), date(2026, 1, 1), date(2026, 2, 1)])

    def test_streak(self):
        logs = {}
        for d in (2, 3, 4):
            for slot in ("morning", "night"):
                logs[(1, slot, date(2026, 11, d))] = LogInfo("taken", d)
        entries = expand_doses([plan(start_date=date(2026, 11, 2), auto_missed_from=date(2026, 11, 2))],
                               logs, date(2026, 11, 2), TODAY, TODAY)
        self.assertEqual(current_streak(group_by_day(entries), TODAY), 3)
        logs[(1, "night", date(2026, 11, 3))] = LogInfo("skipped", 99)
        entries = expand_doses([plan(start_date=date(2026, 11, 2), auto_missed_from=date(2026, 11, 2))],
                               logs, date(2026, 11, 2), TODAY, TODAY)
        self.assertEqual(current_streak(group_by_day(entries), TODAY), 1)
        self.assertEqual(current_streak({}, TODAY), 0)


if __name__ == "__main__":
    unittest.main()
