import 'package:flutter_test/flutter_test.dart';
import 'package:dosecare_app/models/dashboard_summary.dart';
import 'package:dosecare_app/services/dashboard_service.dart';

void main() {
  test('empty summary has no doses and zero completion', () {
    const s = DashboardSummary.empty;
    expect(s.totalDoses, 0);
    expect(s.takenDoses, 0);
    expect(s.completion, 0);
    expect(s.nextDose, isNull);
  });

  test('completion counts only taken doses', () {
    const s = DashboardSummary(todaysDoses: [
      ScheduledDose(
          medicineName: 'A',
          instruction: '1 tablet',
          timeLabel: '9:00 AM',
          status: DoseStatus.taken),
      ScheduledDose(
          medicineName: 'B',
          instruction: '1 capsule',
          timeLabel: '2:00 PM',
          status: DoseStatus.upcoming),
      ScheduledDose(
          medicineName: 'C',
          instruction: '1 tablet',
          timeLabel: '8:00 PM',
          status: DoseStatus.pending),
      ScheduledDose(
          medicineName: 'D',
          instruction: '1 tablet',
          timeLabel: '8:30 PM',
          status: DoseStatus.missed),
    ]);
    expect(s.totalDoses, 4);
    expect(s.takenDoses, 1);
    expect(s.completion, 0.25);
  });

  test('DashboardService returns the empty summary for now', () async {
    final s = await DashboardService().loadSummary();
    expect(s.totalDoses, 0);
    expect(s.activeMedicineCount, 0);
  });
}
