import unittest
from datetime import date, time

from app.services.schedule_logic import (
    ScheduleError,
    course_end_date,
    generate_schedule,
    is_due_on,
    normalize_repeat_days,
)


class GenerateScheduleTests(unittest.TestCase):
    def test_once_daily_is_morning(self):
        plans = generate_schedule("once_daily")
        self.assertEqual([p.slot for p in plans], ["morning"])
        self.assertEqual(plans[0].dose_time, time(8, 0))

    def test_twice_daily_is_morning_and_night(self):
        plans = generate_schedule("twice_daily", food_instruction="after_food")
        self.assertEqual([p.slot for p in plans], ["morning", "night"])
        self.assertTrue(all(p.food_instruction == "after_food" for p in plans))

    def test_three_times_daily_uses_all_slots(self):
        plans = generate_schedule("three_times_daily")
        self.assertEqual(
            [(p.slot, p.dose_time) for p in plans],
            [("morning", time(8, 0)), ("afternoon", time(14, 0)), ("night", time(21, 0))],
        )

    def test_custom_slots_are_sorted_and_unique(self):
        plans = generate_schedule("custom", custom_slots=["night", "morning", "night"])
        self.assertEqual([p.slot for p in plans], ["morning", "night"])

    def test_custom_requires_a_slot(self):
        with self.assertRaises(ScheduleError):
            generate_schedule("custom", custom_slots=[])

    def test_time_override_inside_window(self):
        plans = generate_schedule("once_daily", times={"morning": "07:30"})
        self.assertEqual(plans[0].dose_time, time(7, 30))

    def test_time_override_outside_window_rejected(self):
        with self.assertRaises(ScheduleError):
            generate_schedule("once_daily", times={"morning": "15:00"})

    def test_override_for_unselected_slot_rejected(self):
        with self.assertRaises(ScheduleError):
            generate_schedule("once_daily", times={"night": "20:00"})

    def test_bad_time_text_rejected(self):
        with self.assertRaises(ScheduleError):
            generate_schedule("once_daily", times={"morning": "eight"})

    def test_unknown_frequency_and_food_rejected(self):
        with self.assertRaises(ScheduleError):
            generate_schedule("hourly")
        with self.assertRaises(ScheduleError):
            generate_schedule("once_daily", food_instruction="whenever")


class DueOnTests(unittest.TestCase):
    start = date(2026, 10, 26)  # a Monday

    def test_course_end_is_inclusive(self):
        self.assertEqual(course_end_date(self.start, 7), date(2026, 11, 1))
        self.assertIsNone(course_end_date(self.start, None))

    def test_not_due_before_start_or_after_end(self):
        self.assertFalse(is_due_on(date(2026, 10, 25), self.start, 7, None))
        self.assertTrue(is_due_on(date(2026, 11, 1), self.start, 7, None))
        self.assertFalse(is_due_on(date(2026, 11, 2), self.start, 7, None))

    def test_weekday_filter(self):
        monday_wednesday = [0, 2]
        self.assertTrue(is_due_on(date(2026, 10, 26), self.start, None, monday_wednesday))
        self.assertFalse(is_due_on(date(2026, 10, 27), self.start, None, monday_wednesday))
        self.assertTrue(is_due_on(date(2026, 10, 28), self.start, None, monday_wednesday))

    def test_normalize_repeat_days(self):
        self.assertIsNone(normalize_repeat_days(None))
        self.assertIsNone(normalize_repeat_days([]))
        self.assertIsNone(normalize_repeat_days([0, 1, 2, 3, 4, 5, 6]))
        self.assertEqual(normalize_repeat_days([4, 0, 0]), [0, 4])
        with self.assertRaises(ScheduleError):
            normalize_repeat_days([7])


if __name__ == "__main__":
    unittest.main()
