import 'package:dosecare_app/models/dashboard_models.dart';

/// Test fixtures only. Lives under test/ so it can never ship in the app.
/// These are not real medical records.
class DashboardFixtures {
  DashboardFixtures._();

  static DashboardSummary build() => const DashboardSummary(
        doses: [
          DoseItem(
            id: 's1',
            time: '08:00 AM',
            medicineName: 'Levothyroxine',
            strength: '50mcg',
            instruction: '1 Tablet on empty stomach',
            tag: 'Morning',
            slot: DoseSlot.morning,
            status: DoseStatus.taken,
            takenAtLabel: 'Taken at 8:05 AM',
          ),
          DoseItem(
            id: 's2',
            time: '12:30 PM',
            medicineName: 'Omega-3 Fish Oil',
            strength: '1000mg',
            instruction: '2 Softgels with lunch',
            tag: 'Next Dose',
            slot: DoseSlot.midday,
            status: DoseStatus.next,
            countdownLabel: 'in 42m',
          ),
          DoseItem(
            id: 's3',
            time: '07:00 PM',
            medicineName: 'Metformin',
            strength: '500mg',
            instruction: '1 Tablet with evening meal',
            tag: 'With Meal',
            slot: DoseSlot.evening,
            status: DoseStatus.upcoming,
          ),
          DoseItem(
            id: 's4',
            time: '10:00 PM',
            medicineName: 'Melatonin',
            strength: '3mg',
            instruction: '1 Dissolvable tab before sleep',
            tag: 'Night Routine',
            slot: DoseSlot.night,
            status: DoseStatus.upcoming,
          ),
        ],
        refill: RefillAlert(
          medicineName: 'Vitamin D3',
          daysLeftLabel: '5 Days Left',
          message: '5 softgels remaining. Consider arranging a refill soon.',
        ),
      );
}
