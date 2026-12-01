import 'package:flutter/material.dart';

import '../../models/medication_models.dart';
import '../../models/records_models.dart';
import '../../services/api_service.dart';
import '../../services/records_service.dart';
import '../../state/care_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/app_copy.dart';
import '../../utils/date_labels.dart';
import '../../utils/toast.dart';
import '../../widgets/async_blocks.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/dashboard/dashboard_card.dart';
import '../../widgets/record_card.dart';
import '../../widgets/sheets/appointment_sheet.dart';
import '../../widgets/sheets/doctor_form_sheet.dart';
import '../../widgets/sub_page.dart';
import '../../utils/reminder_helpers.dart';
import '../prescriptions/prescription_detail_screen.dart';
import 'appointment_detail_screen.dart';

/// One doctor: profile, appointment history and prescription history.
class DoctorDetailScreen extends StatefulWidget {
  final CareController care;
  final int doctorId;

  const DoctorDetailScreen({super.key, required this.care, required this.doctorId});

  @override
  State<DoctorDetailScreen> createState() => _DoctorDetailScreenState();
}

class _DoctorDetailScreenState extends State<DoctorDetailScreen> {
  final _service = RecordsService();
  DoctorDetail? _detail;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _detail == null;
      _error = null;
    });
    try {
      final detail = await _service.doctorDetail(widget.doctorId);
      if (mounted) setState(() => _detail = detail);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = AppCopy.requestFailed);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit(DoctorRecord doctor) async {
    List<FieldRecord> fields = const [];
    try {
      fields = await _service.fields();
    } on ApiException {
      // Editing still works without the field chips.
    }
    if (!mounted) return;
    final saved = await showDoctorFormSheet(context, service: _service, fields: fields, existing: doctor);
    if (saved != null && mounted) {
      showToast(context, 'Doctor updated.');
      _load();
    }
  }

  Future<void> _delete(DoctorRecord doctor) async {
    final ok = await confirmRemoval(
      context,
      title: 'Delete doctor?',
      message: '${doctor.name} and their visit history will be removed. '
          'Prescriptions stay in your history without a doctor.',
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    try {
      await _service.deleteDoctor(doctor.id);
      await widget.care.refresh();
      if (!mounted) return;
      showToast(context, 'The doctor has been deleted.');
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    }
  }

  Future<void> _addVisit() async {
    final saved = await showAppointmentSheet(context, service: _service, doctorId: widget.doctorId);
    if (saved != null && mounted) {
      afterAppointmentChange(context, _service, wantsReminders: saved.remindDayBefore || saved.remindOnDay || saved.customReminderAt != null);
      _load();
    }
  }

  Future<void> _openVisit(AppointmentRecord a) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => AppointmentDetailScreen(care: widget.care, appointmentId: a.id)),
    );
    if (mounted) _load();
  }

  Future<void> _editVisit(AppointmentRecord a) async {
    final saved = await showAppointmentSheet(context, service: _service, doctorId: widget.doctorId, existing: a, mode: AppointmentSheetMode.edit);
    if (saved != null && mounted) {
      afterAppointmentChange(context, _service, wantsReminders: saved.remindDayBefore || saved.remindOnDay || saved.customReminderAt != null);
      _load();
    }
  }

  Future<void> _deleteVisit(AppointmentRecord a) async {
    final ok = await confirmRemoval(
      context,
      title: 'Delete visit?',
      message: 'The visit on ${DateLabels.shortDate(a.visitDate)} will be removed.',
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    try {
      await _service.deleteAppointment(a.id);
      if (mounted) afterAppointmentChange(context, _service);
      _load();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    return SubPage(
      title: detail?.doctor.name ?? 'Doctor',
      onRefresh: _load,
      actions: [
        if (detail != null)
          PopupMenuButton<String>(
            tooltip: 'More',
            color: AppColors.card,
            onSelected: (v) => v == 'edit' ? _edit(detail.doctor) : _delete(detail.doctor),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit profile')),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
      ],
      children: [
        if (_loading && detail == null)
          const LoadingBlock()
        else if (detail == null)
          ErrorBlock(message: _error ?? AppCopy.requestFailed, onRetry: _load)
        else ..._content(detail),
      ],
    );
  }

  List<Widget> _content(DoctorDetail detail) {
    final d = detail.doctor;
    return [
      DashboardCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: AppColors.plum,
                  child: Text(
                    d.name.trim().isEmpty ? '?' : d.name.trim()[0].toUpperCase(),
                    style: AppTextStyles.sectionHeading.copyWith(color: AppColors.popcorn),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(d.name, style: AppTextStyles.jakarta(size: 20, weight: FontWeight.w700, color: AppColors.plum)),
                      if (d.specialization != null && d.specialization!.isNotEmpty)
                        Text(d.specialization!, style: AppTextStyles.interText(size: 14)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DetailRow(icon: Icons.folder_open_rounded, label: 'Medical field', value: detail.fieldName),
            DetailRow(icon: Icons.local_hospital_outlined, label: 'Hospital or clinic', value: d.hospital),
            DetailRow(icon: Icons.phone_outlined, label: 'Contact number', value: d.phone),
            DetailRow(icon: Icons.email_outlined, label: 'Email', value: d.email),
            DetailRow(icon: Icons.place_outlined, label: 'Address', value: d.address),
            DetailRow(icon: Icons.notes_rounded, label: 'Notes', value: d.notes),
          ],
        ),
      ),
      SectionTitle(
        'Appointments & visits',
        trailing: TextButton.icon(
          onPressed: _addVisit,
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('New'),
        ),
      ),
      if (detail.appointments.isEmpty)
        const RecordCard(
          icon: Icons.event_note_outlined,
          title: 'No appointments yet',
          subtitle: 'Add an appointment or a past visit to keep track of when you saw this doctor.',
        ),
      for (final a in detail.appointments) ...[
        RecordCard(
          icon: Icons.event_available_outlined,
          title: a.whenLabel,
          subtitle: a.reason,
          extra: [
            if (a.placeLabel.isNotEmpty) a.placeLabel,
            if (a.followUpDate != null) 'Follow-up ${a.followUpLabel}',
            if (a.notes != null && a.notes!.isNotEmpty) a.notes!,
          ].join(' • '),
          onTap: () => _openVisit(a),
          trailing: PopupMenuButton<String>(
            tooltip: 'Visit options',
            color: AppColors.card,
            icon: const Icon(Icons.more_vert_rounded, color: AppColors.mutedText),
            onSelected: (v) => v == 'edit' ? _editVisit(a) : _deleteVisit(a),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit')),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ),
        const SizedBox(height: 10),
      ],
      const SectionTitle('Prescription history'),
      if (detail.prescriptions.isEmpty)
        const RecordCard(
          icon: Icons.description_outlined,
          title: 'No prescriptions yet',
          subtitle: 'Prescriptions that name this doctor appear here.',
        ),
      for (final p in detail.prescriptions) ...[
        RecordCard(
          icon: Icons.receipt_long_outlined,
          title: p.title,
          subtitle: [if (p.fieldName != null) p.fieldName!, DateLabels.shortDate(p.date)].join(' • '),
          trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.mutedText),
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => PrescriptionDetailScreen(care: widget.care, prescriptionId: p.id),
              ),
            );
            if (mounted) _load();
          },
        ),
        const SizedBox(height: 10),
      ],
    ];
  }
}
