import '../models/drug_models.dart';
import '../utils/date_labels.dart';
import 'api_service.dart';

/// Medicine database, prescription-scan parsing and brand changes (Week 11).
class DrugService {
  final ApiService _api;

  DrugService({ApiService? api}) : _api = api ?? ApiService();

  Future<List<DrugBrand>> search(String query, {int limit = 15}) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final response = await _api.send('GET', '/drugs/search', query: {'q': q, 'limit': '$limit'});
    final data = response.data;
    if (data is! List) return const [];
    return data.whereType<Map<String, dynamic>>().map(DrugBrand.fromJson).toList();
  }

  Future<ScanResult> parseScanText(String text) async {
    final response = await _api.send('POST', '/prescription-scan/parse', body: {'text': text});
    return ScanResult.fromJson(response.body);
  }

  /// Whether the optional AI helper is set up on the server.
  Future<bool> aiAvailable() async {
    try {
      final response = await _api.send('GET', '/prescription-scan/ai-status');
      return response.body['available'] == true;
    } on ApiException {
      return false;
    }
  }

  Future<BrandState> brandState(int medicineId) async {
    final response = await _api.send('GET', '/medicines/$medicineId/brand');
    return BrandState.fromJson(response.body);
  }

  /// Records the brand actually bought. The prescription is not changed.
  /// Nothing is compared: this only records what was bought.
  Future<BrandState> changePurchasedBrand(
    int medicineId, {
    int? brandId,
    String? brandName,
    String? strength,
    double? quantity,
    String? note,
    required DateTime today,
  }) async {
    final response = await _api.send(
      'PUT',
      '/medicines/$medicineId/purchased-brand',
      query: {'on': DateLabels.apiDate(today)},
      body: {
        if (brandId != null) 'brand_id': brandId,
        if (brandName != null && brandName.trim().isNotEmpty) 'brand_name': brandName.trim(),
        if (strength != null && strength.trim().isNotEmpty) 'strength': strength.trim(),
        if (quantity != null) 'quantity': quantity,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
    return BrandState.fromJson(response.body);
  }

  Future<List<BrandHistoryItem>> brandHistory(int medicineId) async {
    final response = await _api.send('GET', '/medicines/$medicineId/brand-history');
    final data = response.data;
    if (data is! List) return const [];
    return data.whereType<Map<String, dynamic>>().map(BrandHistoryItem.fromJson).toList();
  }
}
