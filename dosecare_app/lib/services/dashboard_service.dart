import '../models/dashboard_summary.dart';

/// Supplies the data shown on the Today dashboard.
///
/// The backend has no medicine, schedule or stock endpoints yet (those
/// arrive with the prescription and stock weeks), so for now every user
/// has an empty summary. When those endpoints exist, only this method
/// needs to change — the dashboard UI already renders real data.
class DashboardService {
  Future<DashboardSummary> loadSummary() async {
    return DashboardSummary.empty;
  }
}
