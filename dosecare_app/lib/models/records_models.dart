import 'package:flutter/material.dart' show TimeOfDay;
import '../utils/date_labels.dart';
import 'care_models.dart' show MedicineForm;
import 'medication_models.dart';

/// Models for Weeks 7-10: medicine library, appointments, attachments, lab
/// reports and medical field folders. Names end in "Record" (read from the
/// backend) or "Draft" (entered by the user), like the Week 5 models.

String formatFileSize(int? bytes) {
  if (bytes == null) return '';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

// ---------------------------------------------------------------------------
// Week 7: medicine information
// ---------------------------------------------------------------------------

class MedicineInfoRecord {
  final int id;
  final String name;
  final String? dosage;
  final MedicineForm form;
  final String? category;
  final String? notes;
  final int? doctorId;
  final String? doctorName;
  final int? prescriptionId;
  final String? prescriptionLabel;

  const MedicineInfoRecord({
    required this.id,
    required this.name,
    required this.dosage,
    required this.form,
    required this.category,
    required this.notes,
    required this.doctorId,
    required this.doctorName,
    required this.prescriptionId,
    required this.prescriptionLabel,
  });

  String get subtitle => [
        if (dosage != null && dosage!.isNotEmpty) dosage!,
        form.label,
        if (category != null && category!.isNotEmpty) category!,
      ].join(' • ');

  factory MedicineInfoRecord.fromJson(Map<String, dynamic> json) => MedicineInfoRecord(
        id: json['id'] as int,
        name: json['name'] as String,
        dosage: json['dosage'] as String?,
        form: medicineFormFromApi(json['form'] as String),
        category: json['category'] as String?,
        notes: json['notes'] as String?,
        doctorId: json['doctor_id'] as int?,
        doctorName: json['doctor_name'] as String?,
        prescriptionId: json['prescription_id'] as int?,
        prescriptionLabel: json['prescription_label'] as String?,
      );
}

class MedicineInfoDraft {
  final String name;
  final String dosage;
  final MedicineForm form;
  final String category;
  final String notes;
  final int? doctorId;
  final int? prescriptionId;

  const MedicineInfoDraft({
    required this.name,
    this.dosage = '',
    this.form = MedicineForm.tablet,
    this.category = '',
    this.notes = '',
    this.doctorId,
    this.prescriptionId,
  });

  Map<String, dynamic> toJson() => {
        'name': name.trim(),
        if (dosage.trim().isNotEmpty) 'dosage': dosage.trim(),
        'form': form.name,
        if (category.trim().isNotEmpty) 'category': category.trim(),
        if (notes.trim().isNotEmpty) 'notes': notes.trim(),
        if (doctorId != null) 'doctor_id': doctorId,
        if (prescriptionId != null) 'prescription_id': prescriptionId,
      };
}

// ---------------------------------------------------------------------------
// Week 8: doctors, appointments, prescription history
// ---------------------------------------------------------------------------

class DoctorDraft {
  final String name;
  final int? fieldId;
  final String specialization;
  final String hospital;
  final String phone;
  final String email;
  final String address;
  final String notes;

  const DoctorDraft({
    required this.name,
    this.fieldId,
    this.specialization = '',
    this.hospital = '',
    this.phone = '',
    this.email = '',
    this.address = '',
    this.notes = '',
  });

  Map<String, dynamic> toJson() => {
        'name': name.trim(),
        'field_id': fieldId,
        'specialization': specialization.trim(),
        'hospital': hospital.trim(),
        'phone': phone.trim(),
        'email': email.trim(),
        'address': address.trim(),
        'notes': notes.trim(),
      };
}

TimeOfDay? parseHm(String? value) {
  if (value == null || value.isEmpty) return null;
  final parts = value.split(':');
  if (parts.length < 2) return null;
  final h = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  return (h == null || m == null) ? null : TimeOfDay(hour: h, minute: m);
}

String? hmOrNull(TimeOfDay? t) =>
    t == null ? null : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// A doctor visit or a scheduled appointment / follow-up.
class AppointmentRecord {
  final int id;
  final int doctorId;
  final String? doctorName;
  final DateTime visitDate;
  final TimeOfDay? visitTime;
  final String? reason; // the purpose
  final String? clinic;
  final String? location;
  final String? notes;
  final String status; // scheduled | completed | cancelled
  final DateTime? followUpDate;
  final TimeOfDay? followUpTime;
  final int? parentId;
  final bool remindDayBefore;
  final bool remindOnDay;
  final DateTime? customReminderAt;

  const AppointmentRecord({
    required this.id,
    required this.doctorId,
    required this.visitDate,
    required this.reason,
    required this.notes,
    this.doctorName,
    this.visitTime,
    this.clinic,
    this.location,
    this.status = 'scheduled',
    this.followUpDate,
    this.followUpTime,
    this.parentId,
    this.remindDayBefore = false,
    this.remindOnDay = false,
    this.customReminderAt,
  });

  bool get isScheduled => status == 'scheduled';
  bool get isCompleted => status == 'completed';
  bool get isCancelled => status == 'cancelled';

  /// Date and time of the appointment (midnight when no time was set).
  DateTime get startsAt =>
      DateTime(visitDate.year, visitDate.month, visitDate.day, visitTime?.hour ?? 0, visitTime?.minute ?? 0);

  /// Scheduled but its day has already passed: the user should update it.
  bool isOverdue(DateTime today) =>
      isScheduled && visitDate.isBefore(DateTime(today.year, today.month, today.day));

  String get statusLabel => status.isEmpty ? '' : '${status[0].toUpperCase()}${status.substring(1)}';

  String get whenLabel => visitTime == null
      ? DateLabels.shortDate(visitDate)
      : '${DateLabels.shortDate(visitDate)} • ${DateLabels.clock12(visitTime!.hour, visitTime!.minute)}';

  String get followUpLabel => followUpDate == null
      ? ''
      : (followUpTime == null
          ? DateLabels.shortDate(followUpDate!)
          : '${DateLabels.shortDate(followUpDate!)} • ${DateLabels.clock12(followUpTime!.hour, followUpTime!.minute)}');

  String get placeLabel => [
        if (clinic != null && clinic!.isNotEmpty) clinic!,
        if (location != null && location!.isNotEmpty) location!,
      ].join(', ');

  factory AppointmentRecord.fromJson(Map<String, dynamic> json) => AppointmentRecord(
        id: json['id'] as int,
        doctorId: json['doctor_id'] as int,
        doctorName: json['doctor_name'] as String?,
        visitDate: DateLabels.parseApiDate(json['visit_date'] as String),
        visitTime: parseHm(json['visit_time'] as String?),
        reason: json['reason'] as String?,
        clinic: json['clinic'] as String?,
        location: json['location'] as String?,
        notes: json['notes'] as String?,
        status: json['status'] as String? ?? 'scheduled',
        followUpDate: json['follow_up_date'] == null ? null : DateLabels.parseApiDate(json['follow_up_date'] as String),
        followUpTime: parseHm(json['follow_up_time'] as String?),
        parentId: json['parent_id'] as int?,
        remindDayBefore: json['remind_day_before'] as bool? ?? false,
        remindOnDay: json['remind_on_day'] as bool? ?? false,
        customReminderAt:
            json['custom_reminder_at'] == null ? null : DateTime.parse(json['custom_reminder_at'] as String),
      );
}

/// What the user enters when creating, editing or rescheduling an appointment.
class AppointmentDraft {
  final DateTime visitDate;
  final TimeOfDay? visitTime;
  final String reason;
  final String clinic;
  final String location;
  final String notes;
  final bool remindDayBefore;
  final bool remindOnDay;
  final DateTime? customReminderAt;
  final String? status;

  const AppointmentDraft({
    required this.visitDate,
    this.visitTime,
    this.reason = '',
    this.clinic = '',
    this.location = '',
    this.notes = '',
    this.remindDayBefore = true,
    this.remindOnDay = true,
    this.customReminderAt,
    this.status,
  });

  Map<String, dynamic> toJson() => {
        'visit_date': DateLabels.apiDate(visitDate),
        'visit_time': hmOrNull(visitTime),
        'reason': reason.trim(),
        'clinic': clinic.trim(),
        'location': location.trim(),
        'notes': notes.trim(),
        'remind_day_before': remindDayBefore,
        'remind_on_day': remindOnDay,
        'custom_reminder_at': customReminderAt?.toIso8601String(),
        if (status != null) 'status': status,
      };
}

/// A short view of a prescription (used inside doctor and folder screens).
class PrescriptionBrief {
  final int id;
  final String status;
  final DateTime date;
  final int? doctorId;
  final String? doctorName;
  final int? fieldId;
  final String? fieldName;
  final List<String> medicineNames;
  final int attachmentCount;

  const PrescriptionBrief({
    required this.id,
    required this.status,
    required this.date,
    required this.doctorId,
    required this.doctorName,
    required this.fieldId,
    required this.fieldName,
    required this.medicineNames,
    required this.attachmentCount,
  });

  String get title => medicineNames.isEmpty ? 'Prescription' : medicineNames.join(', ');

  factory PrescriptionBrief.fromJson(Map<String, dynamic> json) => PrescriptionBrief(
        id: json['id'] as int,
        status: json['status'] as String,
        date: DateLabels.parseApiDate(json['prescription_date'] as String),
        doctorId: json['doctor_id'] as int?,
        doctorName: json['doctor_name'] as String?,
        fieldId: json['field_id'] as int?,
        fieldName: json['field_name'] as String?,
        medicineNames: [for (final n in (json['medicine_names'] as List? ?? const [])) n as String],
        attachmentCount: json['attachment_count'] as int? ?? 0,
      );
}

class DoctorDetail {
  final DoctorRecord doctor;
  final String? fieldName;
  final List<AppointmentRecord> appointments;
  final List<PrescriptionBrief> prescriptions;

  const DoctorDetail({
    required this.doctor,
    required this.fieldName,
    required this.appointments,
    required this.prescriptions,
  });

  factory DoctorDetail.fromJson(Map<String, dynamic> json) => DoctorDetail(
        doctor: DoctorRecord.fromJson(json['doctor'] as Map<String, dynamic>),
        fieldName: json['field_name'] as String?,
        appointments: [
          for (final a in (json['appointments'] as List? ?? const []))
            AppointmentRecord.fromJson(a as Map<String, dynamic>),
        ],
        prescriptions: [
          for (final p in (json['prescriptions'] as List? ?? const []))
            PrescriptionBrief.fromJson(p as Map<String, dynamic>),
        ],
      );
}

class AttachmentRecord {
  final int id;
  final int prescriptionId;
  final String filename;
  final String contentType;
  final int sizeBytes;

  const AttachmentRecord({
    required this.id,
    required this.prescriptionId,
    required this.filename,
    required this.contentType,
    required this.sizeBytes,
  });

  bool get isPdf => contentType == 'application/pdf';

  factory AttachmentRecord.fromJson(Map<String, dynamic> json) => AttachmentRecord(
        id: json['id'] as int,
        prescriptionId: json['prescription_id'] as int,
        filename: json['filename'] as String,
        contentType: json['content_type'] as String,
        sizeBytes: json['size_bytes'] as int,
      );
}

/// Filters for the prescription history screen. Null = not filtered.
class PrescriptionFilter {
  final String query;
  final int? fieldId;
  final int? doctorId;
  final String? status;
  final DateTime? from;
  final DateTime? to;

  const PrescriptionFilter({
    this.query = '',
    this.fieldId,
    this.doctorId,
    this.status,
    this.from,
    this.to,
  });

  bool get hasFilters => fieldId != null || doctorId != null || status != null || from != null || to != null;

  PrescriptionFilter copyWith({
    String? query,
    int? fieldId,
    int? doctorId,
    String? status,
    DateTime? from,
    DateTime? to,
    bool clearField = false,
    bool clearDoctor = false,
    bool clearStatus = false,
    bool clearFrom = false,
    bool clearTo = false,
  }) =>
      PrescriptionFilter(
        query: query ?? this.query,
        fieldId: clearField ? null : (fieldId ?? this.fieldId),
        doctorId: clearDoctor ? null : (doctorId ?? this.doctorId),
        status: clearStatus ? null : (status ?? this.status),
        from: clearFrom ? null : (from ?? this.from),
        to: clearTo ? null : (to ?? this.to),
      );

  Map<String, String> toQuery() => {
        if (query.trim().isNotEmpty) 'q': query.trim(),
        if (fieldId != null) 'field_id': '$fieldId',
        if (doctorId != null) 'doctor_id': '$doctorId',
        if (status != null) 'status': status!,
        if (from != null) 'date_from': DateLabels.apiDate(from!),
        if (to != null) 'date_to': DateLabels.apiDate(to!),
      };
}

// ---------------------------------------------------------------------------
// Week 9: lab reports
// ---------------------------------------------------------------------------

class LabReportRecord {
  final int id;
  final String title;
  final String? reportType;
  final DateTime reportDate;
  final int? fieldId;
  final String? fieldName;
  final String? notes;
  final bool hasFile;
  final String? filename;
  final String? contentType;
  final int? sizeBytes;

  const LabReportRecord({
    required this.id,
    required this.title,
    required this.reportType,
    required this.reportDate,
    required this.fieldId,
    required this.fieldName,
    required this.notes,
    required this.hasFile,
    required this.filename,
    required this.contentType,
    required this.sizeBytes,
  });

  bool get isPdf => contentType == 'application/pdf';

  String get subtitle => [
        if (reportType != null && reportType!.isNotEmpty) reportType!,
        if (fieldName != null) fieldName!,
        DateLabels.shortDate(reportDate),
      ].join(' • ');

  factory LabReportRecord.fromJson(Map<String, dynamic> json) => LabReportRecord(
        id: json['id'] as int,
        title: json['title'] as String,
        reportType: json['report_type'] as String?,
        reportDate: DateLabels.parseApiDate(json['report_date'] as String),
        fieldId: json['field_id'] as int?,
        fieldName: json['field_name'] as String?,
        notes: json['notes'] as String?,
        hasFile: json['has_file'] as bool? ?? false,
        filename: json['filename'] as String?,
        contentType: json['content_type'] as String?,
        sizeBytes: json['size_bytes'] as int?,
      );
}

class LabReportDraft {
  final String title;
  final String reportType;
  final DateTime reportDate;
  final int? fieldId;
  final String notes;

  const LabReportDraft({
    required this.title,
    required this.reportDate,
    this.reportType = '',
    this.fieldId,
    this.notes = '',
  });

  Map<String, dynamic> toJson() => {
        'title': title.trim(),
        'report_type': reportType.trim(),
        'report_date': DateLabels.apiDate(reportDate),
        'field_id': fieldId,
        'notes': notes.trim(),
      };
}

// ---------------------------------------------------------------------------
// Week 10: medical field folders
// ---------------------------------------------------------------------------

class FolderSummary {
  final int id;
  final String name;
  final String? description;
  final int doctorCount;
  final int prescriptionCount;
  final int labReportCount;
  final int medicineCount;

  const FolderSummary({
    required this.id,
    required this.name,
    required this.description,
    required this.doctorCount,
    required this.prescriptionCount,
    required this.labReportCount,
    required this.medicineCount,
  });

  int get total => doctorCount + prescriptionCount + labReportCount;

  factory FolderSummary.fromJson(Map<String, dynamic> json) => FolderSummary(
        id: json['id'] as int,
        name: json['name'] as String,
        description: json['description'] as String?,
        doctorCount: json['doctor_count'] as int? ?? 0,
        prescriptionCount: json['prescription_count'] as int? ?? 0,
        labReportCount: json['lab_report_count'] as int? ?? 0,
        medicineCount: json['medicine_count'] as int? ?? 0,
      );
}

class FolderMedicine {
  final int medicineId;
  final String name;
  final String? strength;
  final MedicineForm form;
  final int prescriptionId;
  final String prescriptionStatus;

  const FolderMedicine({
    required this.medicineId,
    required this.name,
    required this.strength,
    required this.form,
    required this.prescriptionId,
    required this.prescriptionStatus,
  });

  factory FolderMedicine.fromJson(Map<String, dynamic> json) => FolderMedicine(
        medicineId: json['medicine_id'] as int,
        name: json['name'] as String,
        strength: json['strength'] as String?,
        form: medicineFormFromApi(json['form'] as String),
        prescriptionId: json['prescription_id'] as int,
        prescriptionStatus: json['prescription_status'] as String,
      );
}

class FolderDetail {
  final FieldRecord field;
  final List<DoctorRecord> doctors;
  final List<PrescriptionBrief> prescriptions;
  final List<LabReportRecord> labReports;
  final List<FolderMedicine> medicines;

  const FolderDetail({
    required this.field,
    required this.doctors,
    required this.prescriptions,
    required this.labReports,
    required this.medicines,
  });

  factory FolderDetail.fromJson(Map<String, dynamic> json) => FolderDetail(
        field: FieldRecord.fromJson(json['field'] as Map<String, dynamic>),
        doctors: [
          for (final d in (json['doctors'] as List? ?? const [])) DoctorRecord.fromJson(d as Map<String, dynamic>),
        ],
        prescriptions: [
          for (final p in (json['prescriptions'] as List? ?? const []))
            PrescriptionBrief.fromJson(p as Map<String, dynamic>),
        ],
        labReports: [
          for (final r in (json['lab_reports'] as List? ?? const []))
            LabReportRecord.fromJson(r as Map<String, dynamic>),
        ],
        medicines: [
          for (final m in (json['medicines'] as List? ?? const []))
            FolderMedicine.fromJson(m as Map<String, dynamic>),
        ],
      );
}

// Used by the folder screens when the user types in the search box.
bool matchesQuery(String query, Iterable<String?> haystack) {
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty) return true;
  return haystack.any((h) => h != null && h.toLowerCase().contains(needle));
}
