import '../models/dashboard_models.dart';

/// Single place the Today tab gets its dose/summary data from.
///
/// The backend has no dose-schedule endpoint yet, so this returns an empty
/// [DashboardData]. When schedules exist, only [load] needs to change.
class DashboardRepository {
  Future<DashboardData> load() async => const DashboardData();
}
