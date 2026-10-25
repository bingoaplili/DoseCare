import '../utils/date_labels.dart';
import 'api_service.dart';

/// Marks doses as taken (which lowers the stock automatically) or undoes it.
class DoseService {
  final ApiService _api;

  DoseService({ApiService? api}) : _api = api ?? ApiService();

  Future<void> take({
    required int medicineId,
    required String slot,
    required DateTime day,
  }) async {
    await _api.send(
      'POST',
      '/doses/take',
      body: {
        'medicine_id': medicineId,
        'slot': slot,
        'dose_date': DateLabels.apiDate(day),
      },
      query: {'on': DateLabels.apiDate(day)},
    );
  }

  Future<void> undo(int doseLogId, DateTime day) async {
    await _api.send(
      'DELETE',
      '/doses/$doseLogId',
      query: {'on': DateLabels.apiDate(day)},
    );
  }
}
