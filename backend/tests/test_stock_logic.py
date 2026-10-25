import unittest
from datetime import date

from app.services.stock_logic import RunoutEstimate, assess_stock, estimate_runout, reminder_date

TODAY = date(2026, 10, 26)  # a Monday


class EstimateRunoutTests(unittest.TestCase):
    def test_simple_daily_usage(self):
        # 10 tablets, 1 tablet twice a day, nothing taken yet today:
        # 5 full days are covered, so the first uncovered dose is on day 5.
        e = estimate_runout(TODAY, 10, 1, 2, None, 2, None)
        self.assertEqual(e.days_left, 5)
        self.assertEqual(e.runout_date, date(2026, 10, 31))
        self.assertFalse(e.course_covered)

    def test_doses_already_taken_today_are_not_counted_twice(self):
        # Same pack but one of today's doses is already taken (stock was 10
        # before, now the caller passes 9 with 1 dose left today).
        e = estimate_runout(TODAY, 9, 1, 2, None, 1, None)
        self.assertEqual(e.days_left, 5)

    def test_out_of_stock_runs_out_today_if_doses_remain(self):
        e = estimate_runout(TODAY, 0, 1, 2, None, 2, None)
        self.assertEqual(e.days_left, 0)

    def test_out_of_stock_with_no_doses_left_today_runs_out_tomorrow(self):
        e = estimate_runout(TODAY, 0, 1, 2, None, 0, None)
        self.assertEqual(e.days_left, 1)

    def test_fractional_doses(self):
        e = estimate_runout(TODAY, 3, 0.5, 1, None, 1, None)
        self.assertEqual(e.days_left, 6)

    def test_weekday_schedule_skips_other_days(self):
        # Mon/Wed/Fri only, 3 tablets, 1 per dose: Mon, Wed, Fri used,
        # next Monday is the first uncovered dose (7 days away).
        e = estimate_runout(TODAY, 3, 1, 1, [0, 2, 4], 1, None)
        self.assertEqual(e.runout_date, date(2026, 11, 2))
        self.assertEqual(e.days_left, 7)

    def test_course_ends_before_stock_runs_out(self):
        e = estimate_runout(TODAY, 100, 1, 2, None, 2, date(2026, 10, 30))
        self.assertTrue(e.course_covered)
        self.assertIsNone(e.runout_date)

    def test_stock_runs_out_before_course_ends(self):
        e = estimate_runout(TODAY, 4, 1, 2, None, 2, date(2026, 11, 30))
        self.assertFalse(e.course_covered)
        self.assertEqual(e.days_left, 2)

    def test_very_large_stock_has_no_runout_inside_horizon(self):
        e = estimate_runout(TODAY, 100000, 1, 1, None, 1, None)
        self.assertIsNone(e.runout_date)
        self.assertFalse(e.course_covered)

    def test_invalid_usage_returns_no_estimate(self):
        self.assertEqual(estimate_runout(TODAY, 10, 0, 2, None, 2, None), RunoutEstimate(None, None, False))


class AssessStockTests(unittest.TestCase):
    def plenty(self):
        return RunoutEstimate(None, None, False)

    def test_ok_when_plenty(self):
        a = assess_stock(50, 5, 3, self.plenty(), None, TODAY)
        self.assertEqual(a.level, "ok")
        self.assertFalse(a.needs_attention)

    def test_low_when_at_or_below_threshold(self):
        a = assess_stock(5, 5, 3, self.plenty(), None, TODAY)
        self.assertEqual(a.level, "low")
        self.assertTrue(a.needs_attention)

    def test_out_when_zero(self):
        a = assess_stock(0, 5, 3, RunoutEstimate(TODAY, 0, False), None, TODAY)
        self.assertEqual(a.level, "out")
        self.assertTrue(a.needs_attention)

    def test_refill_due_inside_reminder_window_even_if_not_low(self):
        a = assess_stock(20, 5, 3, RunoutEstimate(date(2026, 10, 28), 2, False), None, TODAY)
        self.assertEqual(a.level, "ok")
        self.assertTrue(a.refill_due)
        self.assertTrue(a.needs_attention)

    def test_not_due_outside_reminder_window(self):
        a = assess_stock(20, 5, 3, RunoutEstimate(date(2026, 11, 5), 10, False), None, TODAY)
        self.assertFalse(a.refill_due)
        self.assertFalse(a.needs_attention)

    def test_no_alert_when_stock_covers_the_whole_course(self):
        a = assess_stock(2, 5, 3, RunoutEstimate(None, None, True), None, TODAY)
        self.assertEqual(a.level, "low")
        self.assertFalse(a.needs_alert)
        self.assertFalse(a.needs_attention)

    def test_snooze_hides_attention_until_the_snooze_date(self):
        est = RunoutEstimate(TODAY, 0, False)
        snoozed = assess_stock(0, 5, 3, est, date(2026, 10, 28), TODAY)
        self.assertTrue(snoozed.needs_alert)
        self.assertTrue(snoozed.snoozed)
        self.assertFalse(snoozed.needs_attention)
        expired = assess_stock(0, 5, 3, est, date(2026, 10, 28), date(2026, 10, 28))
        self.assertFalse(expired.snoozed)
        self.assertTrue(expired.needs_attention)

    def test_reminder_date(self):
        self.assertEqual(reminder_date(RunoutEstimate(date(2026, 11, 5), 10, False), 3), date(2026, 11, 2))
        self.assertIsNone(reminder_date(RunoutEstimate(None, None, False), 3))


if __name__ == "__main__":
    unittest.main()
