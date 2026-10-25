import '../models/medication_models.dart';
import '../models/stock_models.dart';
import '../utils/date_labels.dart';
import 'api_service.dart';

/// Talks to the backend about medicine stock and refill reminders (Week 6).
class StockService {
  final ApiService _api;

  StockService({ApiService? api}) : _api = api ?? ApiService();

  Map<String, String> _on(DateTime day) => {'on': DateLabels.apiDate(day)};

  Future<List<StockRecord>> stocks(DateTime day) async {
    final response = await _api.send('GET', '/stocks', query: _on(day));
    final data = response.data;
    if (data is! List) return const [];
    return data.whereType<Map<String, dynamic>>().map(StockRecord.fromJson).toList();
  }

  /// Creates the stock record, or updates quantity/unit/alert settings.
  Future<StockRecord> saveStock(int medicineId, StockDraft draft, DateTime day) async {
    final response = await _api.send(
      'PUT',
      '/stocks/$medicineId',
      body: draft.toJson(),
      query: _on(day),
    );
    return StockRecord.fromJson(response.body);
  }

  Future<StockRecord> refill(int medicineId, double quantity, DateTime day, {String note = ''}) async {
    final response = await _api.send(
      'POST',
      '/stocks/$medicineId/refill',
      body: {
        'quantity': quantity,
        if (note.trim().isNotEmpty) 'note': note.trim(),
      },
      query: _on(day),
    );
    return StockRecord.fromJson(response.body);
  }

  Future<StockRecord> snooze(int medicineId, int days, DateTime day) async {
    final response = await _api.send(
      'POST',
      '/stocks/$medicineId/snooze',
      body: {'days': days},
      query: _on(day),
    );
    return StockRecord.fromJson(response.body);
  }

  Future<List<StockMovementRecord>> history(int medicineId) async {
    final response = await _api.send('GET', '/stocks/$medicineId/history');
    final data = response.data;
    if (data is! List) return const [];
    return data.whereType<Map<String, dynamic>>().map(StockMovementRecord.fromJson).toList();
  }
}
