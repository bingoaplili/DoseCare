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

  /// Week 9: log a dose as 'taken', 'skipped' or 'missed'. [day] is today's
  /// date; [doseDay] is the day the dose belonged to (defaults to today).
  /// Changing an existing log updates it (stock is adjusted once, on the server).
  Future<void> log({
    required int medicineId,
    required String slot,
    required DateTime day,
    required String status,
    DateTime? doseDay,
  }) async {
    await _api.send(
      'POST',
      '/doses/log',
      body: {
        'medicine_id': medicineId,
        'slot': slot,
        'dose_date': DateLabels.apiDate(doseDay ?? day),
        'status': status,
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
