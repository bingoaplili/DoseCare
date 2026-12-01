import '../models/adherence_models.dart';
import '../utils/date_labels.dart';
import 'api_service.dart';

/// Loads the dose history (Week 9) and the adherence dashboard (Week 10).
class AdherenceService {
  final ApiService _api;

  AdherenceService({ApiService? api}) : _api = api ?? ApiService();

  Future<AdherenceSummary> summary(DateTime day) async {
    final response = await _api.send('GET', '/adherence', query: {'on': DateLabels.apiDate(day)});
    return AdherenceSummary.fromJson(response.body);
  }

  Future<List<DoseHistoryRecord>> history({
    required DateTime day,
    DateTime? start,
    DateTime? end,
    DoseLogStatus? status,
    String query = '',
  }) async {
    final response = await _api.send('GET', '/doses/history', query: {
      'on': DateLabels.apiDate(day),
      if (start != null) 'start': DateLabels.apiDate(start),
      if (end != null) 'end': DateLabels.apiDate(end),
      if (status != null) 'status': status.api,
      if (query.trim().isNotEmpty) 'q': query.trim(),
    });
    final data = response.data;
    if (data is! List) return const [];
    return data.whereType<Map<String, dynamic>>().map(DoseHistoryRecord.fromJson).toList();
  }
}
