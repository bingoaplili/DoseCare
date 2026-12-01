import 'package:flutter/material.dart';

import '../../models/records_models.dart';
import '../../services/api_service.dart';
import '../../services/records_service.dart';
import '../../state/care_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/app_copy.dart';
import '../../utils/date_labels.dart';
import '../../utils/reminder_helpers.dart';
import '../../utils/toast.dart';
import '../../widgets/app_button.dart';
import '../../widgets/async_blocks.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/dashboard/dashboard_card.dart';
import '../../widgets/record_card.dart';
import '../../widgets/sheets/appointment_sheet.dart';
import '../../widgets/sub_page.dart';
import 'appointments_screen.dart' show appointmentStatusColor, appointmentStatusText;
import 'doctor_detail_screen.dart';

/// One appointment: details, status actions, reschedule, follow-ups.
class AppointmentDetailScreen extends StatefulWidget {
  final CareController care;
  final int appointmentId;

  const AppointmentDetailScreen({super.key, required this.care, required this.appointmentId});

  @override
  State<AppointmentDetailScreen> createState() => _AppointmentDetailScreenState();
}

class _AppointmentDetailScreenState extends State<AppointmentDetailScreen> {
  final _service = RecordsService();
  AppointmentRecord? _a;
  List<AppointmentRecord> _related = const []; // earlier / later appointments in the same chain
  String? _error;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _a == null;
      _error = null;
    });
    try {
      final a = await _service.appointment(widget.appointmentId);
      final all = await _service.appointments(scope: 'all', doctorId: a.doctorId, today: DateTime.now());
      if (!mounted) return;
      setState(() {
        _a = a;
        _related = all.where((x) => x.parentId == a.id || x.id == a.parentId).toList();
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = AppCopy.requestFailed);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _changeStatus(AppointmentRecord a, String status, String message) async {
    setState(() => _busy = true);
    try {
      await _service.setAppointmentStatus(a.id, status);
      if (!mounted) return;
      showToast(context, message);
      afterAppointmentChange(context, _service, wantsReminders: status == 'scheduled');
      await _load();
      // "If the doctor recommends another follow-up": offer it right after completing.
      if (status == 'completed' && mounted) await _askForFollowUp();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _askForFollowUp() async {
    final a = _a;
    if (a == null || a.followUpDate != null) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Another follow-up?'),
        content: const Text('Did the doctor ask you to come back? You can schedule the next visit now.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Not now')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Schedule follow-up')),
        ],
      ),
    );
    if (yes == true && mounted) await _sheet(AppointmentSheetMode.followUp);
  }

  Future<void> _sheet(AppointmentSheetMode mode) async {
    final a = _a;
    if (a == null) return;
    final saved = await showAppointmentSheet(context, service: _service, existing: a, mode: mode);
    if (saved != null && mounted) {
      showToast(context, mode == AppointmentSheetMode.followUp ? 'Follow-up scheduled.' : 'Appointment updated.');
      afterAppointmentChange(context, _service, wantsReminders: saved.remindDayBefore || saved.remindOnDay || saved.customReminderAt != null);
      _load();
    }
  }

  Future<void> _cancel(AppointmentRecord a) async {
    final ok = await confirmRemoval(
      context,
      title: 'Cancel appointment?',
      message: 'The appointment on ${a.whenLabel} will be marked as cancelled and its reminders removed. It stays in your history.',
      confirmLabel: 'Cancel appointment',
    );
    if (ok && mounted) await _changeStatus(a, 'cancelled', 'Appointment cancelled.');
  }

  Future<void> _delete(AppointmentRecord a) async {
    final ok = await confirmRemoval(
      context,
      title: 'Delete appointment?',
      message: 'This permanently removes the appointment from your history.',
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    try {
      await _service.deleteAppointment(a.id);
      if (!mounted) return;
      afterAppointmentChange(context, _service);
      showToast(context, 'The appointment has been deleted.');
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = _a;
    return SubPage(
      title: 'Appointment',
      onRefresh: _load,
      actions: [
        if (a != null)
          PopupMenuButton<String>(
            tooltip: 'More',
            color: AppColors.card,
            onSelected: (v) {
              switch (v) {
                case 'edit':
                  _sheet(AppointmentSheetMode.edit);
                  break;
                case 'delete':
                  _delete(a);
                  break;
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit details')),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
      ],
      children: [
        if (_loading && a == null)
          const LoadingBlock()
        else if (a == null)
          ErrorBlock(message: _error ?? AppCopy.requestFailed, onRetry: _load)
        else ..._content(a),
      ],
    );
  }

  List<Widget> _content(AppointmentRecord a) {
    final today = DateTime.now();
    final reminders = [
      if (a.remindDayBefore) 'The day before, 9:00 AM',
      if (a.remindOnDay) 'On the day, 8:00 AM',
      if (a.customReminderAt != null)
        'Custom: ${DateLabels.shortDate(a.customReminderAt!)} ${DateLabels.clock12(a.customReminderAt!.hour, a.customReminderAt!.minute)}',
    ];
    return [
      DashboardCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(a.whenLabel, style: AppTextStyles.jakarta(size: 20, weight: FontWeight.w700, color: AppColors.plum)),
                ),
                StatusChip(label: appointmentStatusText(a, today), color: appointmentStatusColor(a, today)),
              ],
            ),
            const SizedBox(height: 10),
            DetailRow(icon: Icons.medical_services_outlined, label: 'Doctor', value: a.doctorName),
            DetailRow(icon: Icons.flag_outlined, label: 'Purpose', value: a.reason),
            DetailRow(icon: Icons.local_hospital_outlined, label: 'Clinic or hospital', value: a.clinic),
            DetailRow(icon: Icons.place_outlined, label: 'Location', value: a.location),
            DetailRow(icon: Icons.event_repeat_rounded, label: 'Follow-up', value: a.followUpDate == null ? null : a.followUpLabel),
            DetailRow(icon: Icons.notifications_active_outlined, label: 'Reminders', value: reminders.isEmpty ? 'None' : reminders.join('\n')),
            DetailRow(icon: Icons.notes_rounded, label: 'Notes', value: a.notes),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => DoctorDetailScreen(care: widget.care, doctorId: a.doctorId)),
                ),
                icon: const Icon(Icons.person_outline_rounded, size: 18),
                label: const Text('View doctor'),
              ),
            ),
          ],
        ),
      ),
      const SectionTitle('Actions'),
      if (a.isScheduled) ...[
        AppButton(
          label: 'Mark as completed',
          trailingIcon: Icons.check_circle_outline_rounded,
          onPressed: _busy ? null : () => _changeStatus(a, 'completed', 'Marked as completed.'),
        ),
        const SizedBox(height: 10),
        _outlined('Reschedule', Icons.edit_calendar_rounded, () => _sheet(AppointmentSheetMode.reschedule)),
        const SizedBox(height: 10),
        _outlined('Schedule a follow-up', Icons.event_repeat_rounded, () => _sheet(AppointmentSheetMode.followUp)),
        const SizedBox(height: 10),
        _outlined('Cancel appointment', Icons.event_busy_outlined, () => _cancel(a)),
      ] else ...[
        if (a.isCompleted) ...[
          _outlined('Schedule a follow-up', Icons.event_repeat_rounded, () => _sheet(AppointmentSheetMode.followUp)),
          const SizedBox(height: 10),
        ],
        _outlined(
          a.isCancelled ? 'Reschedule' : 'Reopen as scheduled',
          Icons.restore_rounded,
          a.isCancelled
              ? () => _sheet(AppointmentSheetMode.reschedule)
              : () => _changeStatus(a, 'scheduled', 'Appointment is scheduled again.'),
        ),
      ],
      if (_related.isNotEmpty) ...[
        const SectionTitle('Linked appointments'),
        for (final r in _related) ...[
          RecordCard(
            icon: r.id == a.parentId ? Icons.undo_rounded : Icons.redo_rounded,
            title: r.id == a.parentId ? 'Previous appointment' : 'Follow-up appointment',
            subtitle: [r.whenLabel, if (r.reason != null && r.reason!.isNotEmpty) r.reason!].join(' • '),
            trailing: StatusChip(label: appointmentStatusText(r, today), color: appointmentStatusColor(r, today)),
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => AppointmentDetailScreen(care: widget.care, appointmentId: r.id)),
              );
              if (mounted) _load();
            },
          ),
          const SizedBox(height: 10),
        ],
      ],
    ];
  }

  Widget _outlined(String label, IconData icon, VoidCallback onPressed) => OutlinedButton.icon(
        onPressed: _busy ? null : onPressed,
        icon: Icon(icon),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.plum,
          side: const BorderSide(color: AppColors.hairline),
          minimumSize: const Size.fromHeight(52),
          shape: const StadiumBorder(),
        ),
      );
}
