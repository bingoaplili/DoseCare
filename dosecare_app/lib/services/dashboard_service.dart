import '../models/dashboard_summary.dart';
import '../models/stock_models.dart';
import '../utils/date_labels.dart';
import 'api_service.dart';

/// Supplies the data shown on the Today dashboard.
///
/// [fetchToday] loads the real schedule, stock counts and recent activity
/// from the backend (Weeks 5-6). [loadSummary] is the original offline
/// fallback that returns an empty summary; it is kept so existing callers
/// and tests keep working.
class DashboardService {
  final ApiService? _api;

  DashboardService({ApiService? api}) : _api = api;

  Future<DashboardSummary> loadSummary() async {
    return DashboardSummary.empty;
  }

  Future<DashboardToday> fetchToday(DateTime day) async {
    final response = await (_api ?? ApiService()).send(
      'GET',
      '/dashboard/today',
      query: {'on': DateLabels.apiDate(day)},
    );
    return DashboardToday.fromJson(response.body);
  }
}
