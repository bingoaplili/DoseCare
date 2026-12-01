import '../models/medication_models.dart';
import '../utils/date_labels.dart';
import 'api_service.dart';

/// Talks to the backend about doctors, medical fields and prescriptions
/// (Week 5). Screens call this; this calls [ApiService].
class MedicationService {
  final ApiService _api;

  MedicationService({ApiService? api}) : _api = api ?? ApiService();

  List<Map<String, dynamic>> _items(ApiResponse response) {
    final data = response.data;
    if (data is! List) return const [];
    return data.whereType<Map<String, dynamic>>().toList();
  }

  Future<List<FieldRecord>> fields() async {
    final response = await _api.send('GET', '/fields');
    return _items(response).map(FieldRecord.fromJson).toList();
  }

  Future<FieldRecord> createField(String name) async {
    final response = await _api.send('POST', '/fields', body: {'name': name.trim()});
    return FieldRecord.fromJson(response.body);
  }

  Future<List<DoctorRecord>> doctors() async {
    final response = await _api.send('GET', '/doctors');
    return _items(response).map(DoctorRecord.fromJson).toList();
  }

  Future<DoctorRecord> createDoctor({
    required String name,
    int? fieldId,
    String hospital = '',
  }) async {
    final response = await _api.send('POST', '/doctors', body: {
      'name': name.trim(),
      if (fieldId != null) 'field_id': fieldId,
      if (hospital.trim().isNotEmpty) 'hospital': hospital.trim(),
    });
    return DoctorRecord.fromJson(response.body);
  }

  Future<List<PrescriptionRecord>> prescriptions() async {
    final response = await _api.send('GET', '/prescriptions');
    return _items(response).map(PrescriptionRecord.fromJson).toList();
  }

  Future<PrescriptionRecord> createPrescription(PrescriptionDraft draft, DateTime today) async {
    final response = await _api.send(
      'POST',
      '/prescriptions',
      body: draft.toJson(),
      query: {'on': DateLabels.apiDate(today)},
    );
    return PrescriptionRecord.fromJson(response.body);
  }

  /// [status] is "active" or "completed".
  Future<void> setStatus(int prescriptionId, String status) async {
    await _api.send('PATCH', '/prescriptions/$prescriptionId/status', body: {'status': status});
  }

  Future<void> pauseMedicine(int medicineId, DateTime today) async {
    await _api.send('POST', '/medicines/$medicineId/pause', query: {'on': DateLabels.apiDate(today)});
  }

  Future<void> resumeMedicine(int medicineId, DateTime today) async {
    await _api.send('POST', '/medicines/$medicineId/resume', query: {'on': DateLabels.apiDate(today)});
  }

  /// [times] maps a slot (e.g. "extra1") to "HH:MM". Doses already recorded are not changed.
  Future<void> setReminderTimes(int medicineId, Map<String, String> times) async {
    await _api.send('PUT', '/medicines/$medicineId/reminder-times', body: {'times': times});
  }

  Future<void> deletePrescription(int prescriptionId) async {
    await _api.send('DELETE', '/prescriptions/$prescriptionId');
  }
}
