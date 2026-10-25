import 'package:flutter_test/flutter_test.dart';
import 'package:dosecare_app/models/dashboard_summary.dart';
import 'package:dosecare_app/models/medication_models.dart';
import 'package:dosecare_app/models/stock_models.dart';
import 'package:dosecare_app/utils/dashboard_mapper.dart';

void main() {
  group('MedicineDraft', () {
    test('twice daily builds morning and night with default times', () {
      final draft = MedicineDraft(
        name: ' Metformin ',
        strength: '500 mg',
        frequency: DoseFrequency.twiceDaily,
        food: FoodInstruction.afterFood,
        durationDays: 7,
      );
      final json = draft.toJson();
      expect(json['name'], 'Metformin');
      expect(json['frequency'], 'twice_daily');
      expect(json['times'], {'morning': '08:00', 'night': '21:00'});
      expect(json['food_instruction'], 'after_food');
      expect(json['duration_days'], 7);
      expect(json.containsKey('custom_slots'), isFalse);
      expect(json.containsKey('repeat_days'), isFalse);
    });

    test('custom frequency sends only the chosen slots, in day order', () {
      final draft = MedicineDraft(
        name: 'Vitamin D',
        frequency: DoseFrequency.custom,
        customSlots: {ScheduleSlot.night, ScheduleSlot.morning},
        repeatDays: {4, 0},
      );
      final json = draft.toJson();
      expect(json['custom_slots'], ['morning', 'night']);
      expect(json['repeat_days'], [0, 4]);
    });

    test('schedule preview lists each slot', () {
      final draft = MedicineDraft(name: 'A', frequency: DoseFrequency.threeTimesDaily);
      expect(draft.schedulePreview, 'Morning 8:00 AM, Afternoon 2:00 PM, Night 9:00 PM');
    });
  });

  group('Stock models', () {
    test('StockRecord parses the backend response', () {
      final record = StockRecord.fromJson({
        'medicine_id': 3,
        'medicine_name': 'Metformin',
        'strength': '500 mg',
        'form': 'tablet',
        'dose_amount': 1.0,
        'doses_per_day': 2,
        'has_stock': true,
        'quantity': 6.0,
        'unit': 'tablets',
        'low_stock_threshold': 5.0,
        'remind_before_days': 3,
        'expiry_date': null,
        'level': 'ok',
        'refill_due': true,
        'needs_attention': true,
        'snoozed': false,
        'snoozed_until': null,
        'estimated_runout_date': '2026-10-29',
        'days_left': 3,
        'refill_reminder_date': '2026-10-26',
        'course_covered': false,
      });
      expect(record.statusLabel, 'Refill soon');
      expect(record.quantityLabel, '6 tablets');
      expect(record.lastsLabel, 'About 3 days left.');
      expect(record.runoutDate, DateTime(2026, 10, 29));
    });

    test('a medicine without stock asks for setup', () {
      final record = StockRecord.fromJson({
        'medicine_id': 1,
        'medicine_name': 'A',
        'form': 'capsule',
        'dose_amount': 1,
        'doses_per_day': 1,
        'has_stock': false,
        'level': 'no_stock',
      });
      expect(record.statusLabel, 'Not set up');
      expect(record.unit, StockUnit.capsules);
    });
  });

  group('summaryFromToday', () {
    final today = DashboardToday.fromJson({
      'for_date': '2026-10-26',
      'active_medicine_count': 1,
      'needs_attention_count': 2,
      'doses': [
        {
          'medicine_id': 1,
          'medicine_name': 'Metformin',
          'strength': '500 mg',
          'form': 'tablet',
          'dose_amount': 1.0,
          'unit': 'tablets',
          'slot': 'morning',
          'dose_time': '08:00',
          'food_instruction': 'after_food',
          'taken': true,
          'dose_log_id': 9,
        },
        {
          'medicine_id': 1,
          'medicine_name': 'Metformin',
          'strength': '500 mg',
          'form': 'tablet',
          'dose_amount': 1.0,
          'unit': 'tablets',
          'slot': 'night',
          'dose_time': '21:00',
          'food_instruction': 'any',
          'taken': false,
        },
      ],
      'recent_activity': [],
    });

    test('maps taken, upcoming and the next dose', () {
      final summary = summaryFromToday(today, DateTime(2026, 10, 26, 10, 0));
      expect(summary.totalDoses, 2);
      expect(summary.takenDoses, 1);
      expect(summary.todaysDoses[1].status, DoseStatus.upcoming);
      expect(summary.nextDose?.timeLabel, '9:00 PM');
      expect(summary.todaysDoses[0].instruction, '1 tablet · After food');
      expect(summary.todaysDoses[0].medicineName, 'Metformin 500 mg');
      expect(summary.activeMedicineCount, 1);
      expect(summary.lowStockCount, 2);
    });

    test('an untaken dose whose time has passed is pending', () {
      final summary = summaryFromToday(today, DateTime(2026, 10, 26, 22, 0));
      expect(summary.todaysDoses[1].status, DoseStatus.pending);
      expect(summary.nextDose?.status, DoseStatus.pending);
    });
  });
}
