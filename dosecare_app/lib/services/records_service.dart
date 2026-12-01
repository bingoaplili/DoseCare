import 'dart:typed_data';

import '../models/medication_models.dart';
import '../models/records_models.dart';
import '../utils/date_labels.dart';
import 'api_service.dart';

/// Talks to the backend about Weeks 7-10: the medicine library, doctors and
/// appointments, prescription history and attachments, lab reports and
/// medical field folders. Screens call this; this calls [ApiService].
class RecordsService {
  final ApiService _api;

  RecordsService({ApiService? api}) : _api = api ?? ApiService();

  List<Map<String, dynamic>> _items(ApiResponse response) {
    final data = response.data;
    if (data is! List) return const [];
    return data.whereType<Map<String, dynamic>>().toList();
  }

  Map<String, String> _on(DateTime day) => {'on': DateLabels.apiDate(day)};

  // ---------- Week 7: medicine information ----------

  Future<List<MedicineInfoRecord>> medicineInfos({String query = ''}) async {
    final response = await _api.send(
      'GET',
      '/medicine-info',
      query: {if (query.trim().isNotEmpty) 'q': query.trim()},
    );
    return _items(response).map(MedicineInfoRecord.fromJson).toList();
  }

  Future<MedicineInfoRecord> medicineInfo(int id) async {
    final response = await _api.send('GET', '/medicine-info/$id');
    return MedicineInfoRecord.fromJson(response.body);
  }

  Future<MedicineInfoRecord> createMedicineInfo(MedicineInfoDraft draft) async {
    final response = await _api.send('POST', '/medicine-info', body: draft.toJson());
    return MedicineInfoRecord.fromJson(response.body);
  }

  Future<MedicineInfoRecord> updateMedicineInfo(int id, MedicineInfoDraft draft) async {
    // PUT replaces the entry, so cleared optional fields are sent as null.
    final body = {
      'name': draft.name.trim(),
      'dosage': draft.dosage.trim().isEmpty ? null : draft.dosage.trim(),
      'form': draft.form.name,
      'category': draft.category.trim().isEmpty ? null : draft.category.trim(),
      'notes': draft.notes.trim().isEmpty ? null : draft.notes.trim(),
      'doctor_id': draft.doctorId,
      'prescription_id': draft.prescriptionId,
    };
    final response = await _api.send('PUT', '/medicine-info/$id', body: body);
    return MedicineInfoRecord.fromJson(response.body);
  }

  Future<void> deleteMedicineInfo(int id) async {
    await _api.send('DELETE', '/medicine-info/$id');
  }

  // ---------- Week 8: doctors and appointments ----------

  Future<List<DoctorRecord>> doctors({String query = ''}) async {
    final response = await _api.send(
      'GET',
      '/doctors',
      query: {if (query.trim().isNotEmpty) 'q': query.trim()},
    );
    return _items(response).map(DoctorRecord.fromJson).toList();
  }

  Future<DoctorDetail> doctorDetail(int id) async {
    final response = await _api.send('GET', '/doctors/$id');
    return DoctorDetail.fromJson(response.body);
  }

  Future<DoctorRecord> createDoctor(DoctorDraft draft) async {
    final response = await _api.send('POST', '/doctors', body: draft.toJson());
    return DoctorRecord.fromJson(response.body);
  }

  Future<DoctorRecord> updateDoctor(int id, DoctorDraft draft) async {
    final response = await _api.send('PUT', '/doctors/$id', body: draft.toJson());
    return DoctorRecord.fromJson(response.body);
  }

  Future<void> deleteDoctor(int id) async {
    await _api.send('DELETE', '/doctors/$id');
  }

  Future<List<AppointmentRecord>> appointments({String scope = 'all', int? doctorId, required DateTime today}) async {
    final response = await _api.send('GET', '/appointments', query: {
      'scope': scope,
      if (doctorId != null) 'doctor_id': '$doctorId',
      ..._on(today),
    });
    return _items(response).map(AppointmentRecord.fromJson).toList();
  }

  Future<AppointmentRecord> appointment(int id) async {
    final response = await _api.send('GET', '/appointments/$id');
    return AppointmentRecord.fromJson(response.body);
  }

  Future<AppointmentRecord> createAppointment(int doctorId, AppointmentDraft draft) async {
    final response = await _api.send('POST', '/doctors/$doctorId/appointments', body: draft.toJson());
    return AppointmentRecord.fromJson(response.body);
  }

  /// Edit or reschedule. Follow-up links are kept by the server.
  Future<AppointmentRecord> updateAppointment(int id, AppointmentDraft draft) async {
    final response = await _api.send('PUT', '/appointments/$id', body: draft.toJson());
    return AppointmentRecord.fromJson(response.body);
  }

  Future<AppointmentRecord> setAppointmentStatus(int id, String status) async {
    final response = await _api.send('PATCH', '/appointments/$id/status', body: {'status': status});
    return AppointmentRecord.fromJson(response.body);
  }

  /// Schedules the next appointment with the same doctor, linked to [id].
  Future<AppointmentRecord> createFollowUp(int id, AppointmentDraft draft) async {
    final body = Map<String, dynamic>.of(draft.toJson())..remove('status');
    final response = await _api.send('POST', '/appointments/$id/follow-up', body: body);
    return AppointmentRecord.fromJson(response.body);
  }

  Future<void> deleteAppointment(int id) async {
    await _api.send('DELETE', '/appointments/$id');
  }

  // ---------- Week 8: prescription history and photos ----------

  Future<List<PrescriptionRecord>> prescriptions(PrescriptionFilter filter) async {
    final response = await _api.send('GET', '/prescriptions', query: filter.toQuery());
    return _items(response).map(PrescriptionRecord.fromJson).toList();
  }

  Future<PrescriptionRecord> prescription(int id) async {
    final response = await _api.send('GET', '/prescriptions/$id');
    return PrescriptionRecord.fromJson(response.body);
  }

  Future<PrescriptionRecord> updatePrescription(
    int id, {
    required int? doctorId,
    required int? fieldId,
    required DateTime date,
    required String notes,
    required DateTime today,
  }) async {
    final response = await _api.send(
      'PUT',
      '/prescriptions/$id',
      body: {
        'doctor_id': doctorId,
        'field_id': fieldId,
        'prescription_date': DateLabels.apiDate(date),
        'notes': notes.trim().isEmpty ? null : notes.trim(),
      },
      query: _on(today),
    );
    return PrescriptionRecord.fromJson(response.body);
  }

  Future<List<AttachmentRecord>> attachments(int prescriptionId) async {
    final response = await _api.send('GET', '/prescriptions/$prescriptionId/attachments');
    return _items(response).map(AttachmentRecord.fromJson).toList();
  }

  Future<AttachmentRecord> uploadAttachment(int prescriptionId, Uint8List bytes, String filename) async {
    final response = await _api.upload(
      'POST',
      '/prescriptions/$prescriptionId/attachments',
      bytes: bytes,
      query: {'filename': filename},
    );
    return AttachmentRecord.fromJson(response.body);
  }

  Future<Uint8List> downloadAttachment(int id) => _api.download('/attachments/$id/file');

  Future<void> deleteAttachment(int id) async {
    await _api.send('DELETE', '/attachments/$id');
  }

  // ---------- Week 9: lab reports ----------

  Future<List<LabReportRecord>> labReports({
    String query = '',
    int? fieldId,
    String? reportType,
    DateTime? from,
    DateTime? to,
  }) async {
    final response = await _api.send('GET', '/lab-reports', query: {
      if (query.trim().isNotEmpty) 'q': query.trim(),
      if (fieldId != null) 'field_id': '$fieldId',
      if (reportType != null) 'report_type': reportType,
      if (from != null) 'date_from': DateLabels.apiDate(from),
      if (to != null) 'date_to': DateLabels.apiDate(to),
    });
    return _items(response).map(LabReportRecord.fromJson).toList();
  }

  Future<LabReportRecord> labReport(int id) async {
    final response = await _api.send('GET', '/lab-reports/$id');
    return LabReportRecord.fromJson(response.body);
  }

  Future<LabReportRecord> createLabReport(LabReportDraft draft, DateTime today) async {
    final response = await _api.send('POST', '/lab-reports', body: draft.toJson(), query: _on(today));
    return LabReportRecord.fromJson(response.body);
  }

  Future<LabReportRecord> updateLabReport(int id, LabReportDraft draft, DateTime today) async {
    final response = await _api.send('PUT', '/lab-reports/$id', body: draft.toJson(), query: _on(today));
    return LabReportRecord.fromJson(response.body);
  }

  Future<void> deleteLabReport(int id) async {
    await _api.send('DELETE', '/lab-reports/$id');
  }

  Future<LabReportRecord> uploadLabReportFile(int id, Uint8List bytes, String filename) async {
    final response = await _api.upload('PUT', '/lab-reports/$id/file', bytes: bytes, query: {'filename': filename});
    return LabReportRecord.fromJson(response.body);
  }

  Future<Uint8List> downloadLabReportFile(int id) => _api.download('/lab-reports/$id/file');

  Future<void> removeLabReportFile(int id) async {
    await _api.send('DELETE', '/lab-reports/$id/file');
  }

  // ---------- Week 10: medical field folders ----------

  Future<List<FolderSummary>> folders() async {
    final response = await _api.send('GET', '/fields/folders');
    return _items(response).map(FolderSummary.fromJson).toList();
  }

  Future<FolderDetail> folderDetail(int fieldId) async {
    final response = await _api.send('GET', '/fields/$fieldId/folder');
    return FolderDetail.fromJson(response.body);
  }

  Future<FieldRecord> createField(String name, String description) async {
    final response = await _api.send('POST', '/fields', body: {
      'name': name.trim(),
      if (description.trim().isNotEmpty) 'description': description.trim(),
    });
    return FieldRecord.fromJson(response.body);
  }

  Future<FieldRecord> updateField(int id, String name, String description) async {
    final response = await _api.send('PUT', '/fields/$id', body: {
      'name': name.trim(),
      'description': description.trim().isEmpty ? null : description.trim(),
    });
    return FieldRecord.fromJson(response.body);
  }

  Future<void> deleteField(int id) async {
    await _api.send('DELETE', '/fields/$id');
  }

  Future<List<FieldRecord>> fields() async {
    final response = await _api.send('GET', '/fields');
    return _items(response).map(FieldRecord.fromJson).toList();
  }
}
