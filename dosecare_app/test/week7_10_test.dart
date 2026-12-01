import 'package:flutter_test/flutter_test.dart';
import 'package:dosecare_app/models/adherence_models.dart';
import 'package:dosecare_app/models/records_models.dart';
import 'package:dosecare_app/models/stock_models.dart';

void main() {
  group('Medicine library models', () {
    test('draft only sends filled optional fields', () {
      final json = const MedicineInfoDraft(name: ' Metformin ', dosage: '500 mg').toJson();
      expect(json['name'], 'Metformin');
      expect(json['dosage'], '500 mg');
      expect(json['form'], 'tablet');
      expect(json.containsKey('category'), isFalse);
      expect(json.containsKey('doctor_id'), isFalse);
    });

    test('record parses links and builds a subtitle', () {
      final record = MedicineInfoRecord.fromJson({
        'id': 1,
        'name': 'Amoxicillin',
        'dosage': '250 mg',
        'form': 'capsule',
        'category': 'Antibiotic',
        'notes': null,
        'doctor_id': 3,
        'doctor_name': 'Dr. Rahman',
        'prescription_id': null,
        'prescription_label': null,
      });
      expect(record.subtitle, '250 mg • Capsule • Antibiotic');
      expect(record.doctorId, 3);
    });
  });

  group('Prescription filter', () {
    test('toQuery contains only the filters that are set', () {
      expect(const PrescriptionFilter().toQuery(), isEmpty);
      final filter = PrescriptionFilter(query: ' heart ', fieldId: 2, status: 'active', from: DateTime(2026, 1, 5));
      expect(filter.toQuery(), {'q': 'heart', 'field_id': '2', 'status': 'active', 'date_from': '2026-01-05'});
      expect(filter.hasFilters, isTrue);
      expect(filter.copyWith(clearField: true, clearStatus: true, clearFrom: true).hasFilters, isFalse);
    });
  });

  group('Files and reports', () {
    test('file sizes are readable', () {
      expect(formatFileSize(512), '512 B');
      expect(formatFileSize(2048), '2 KB');
      expect(formatFileSize(5 * 1024 * 1024), '5.0 MB');
    });

    test('lab report detects PDFs', () {
      final report = LabReportRecord.fromJson({
        'id': 1,
        'title': 'CBC',
        'report_date': '2026-10-01',
        'has_file': true,
        'content_type': 'application/pdf',
        'size_bytes': 1000,
      });
      expect(report.isPdf, isTrue);
      expect(report.hasFile, isTrue);
    });
  });

  group('Adherence models', () {
    test('no scheduled doses gives no percentage, never an invented 0%', () {
      final counts = AdherenceCounts.fromJson({'scheduled': 0, 'taken': 0, 'skipped': 0, 'missed': 0, 'percent': null});
      expect(counts.hasData, isFalse);
      expect(counts.percentLabel, '—');
      expect(counts.fraction, isNull);
    });

    test('summary parses counts and chart points', () {
      final summary = AdherenceSummary.fromJson({
        'overall': {'scheduled': 10, 'taken': 8, 'skipped': 1, 'missed': 1, 'percent': 80.0},
        'daily': [
          {'day': '2026-11-04', 'scheduled': 2, 'taken': 2, 'skipped': 0, 'missed': 0, 'percent': 100.0},
        ],
        'weekly': [
          {'start': '2026-11-02', 'label': 'Nov 2', 'scheduled': 4, 'taken': 3, 'skipped': 0, 'missed': 1, 'percent': 75.0},
        ],
        'streak_days': 3,
      });
      expect(summary.hasData, isTrue);
      expect(summary.overall.percentLabel, '80%');
      expect(summary.daily.single.counts.taken, 2);
      expect(summary.weekly.single.label, 'Nov 2');
      expect(summary.streakDays, 3);
    });

    test('dose status parsing falls back safely', () {
      expect(DoseLogStatus.fromApi('skipped'), DoseLogStatus.skipped);
      expect(DoseLogStatus.fromApi('unknown'), DoseLogStatus.missed);
    });
  });

  group('Dose records from the dashboard', () {
    test('older responses without a status still work', () {
      final dose = DoseRecord.fromJson({
        'medicine_id': 1,
        'medicine_name': 'A',
        'dose_amount': 1,
        'slot': 'morning',
        'dose_time': '08:00',
        'food_instruction': 'after_food',
        'taken': true,
        'dose_log_id': 5,
      });
      expect(dose.status, 'taken');
    });
  });
}
