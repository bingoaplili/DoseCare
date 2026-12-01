import 'package:flutter/material.dart';

import '../../models/medication_models.dart';
import '../../models/records_models.dart';
import '../../services/api_service.dart';
import '../../services/records_service.dart';
import '../../state/care_controller.dart';
import '../../theme/app_colors.dart';
import '../../utils/app_copy.dart';
import '../../utils/reminder_helpers.dart';
import '../../utils/toast.dart';
import '../../widgets/async_blocks.dart';
import '../../widgets/empty_state_card.dart';
import '../../widgets/filter_pill.dart';
import '../../widgets/record_card.dart';
import '../../widgets/sheets/appointment_sheet.dart';
import '../../widgets/sub_page.dart';
import 'appointment_detail_screen.dart';

Color appointmentStatusColor(AppointmentRecord a, DateTime today) {
  if (a.isCompleted) return AppColors.success;
  if (a.isCancelled) return AppColors.mutedText;
  return a.isOverdue(today) ? AppColors.warning : AppColors.cerulean;
}

String appointmentStatusText(AppointmentRecord a, DateTime today) =>
    a.isOverdue(today) ? 'Needs update' : a.statusLabel;

/// Upcoming appointments and appointment history, across all doctors.
class AppointmentsScreen extends StatefulWidget {
  final CareController care;
  const AppointmentsScreen({super.key, required this.care});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  final _service = RecordsService();
  String _scope = 'upcoming';
  List<AppointmentRecord> _items = const [];
  List<DoctorRecord> _doctors = const [];
  bool _loading = true;
  String? _error;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _loadDoctors();
  }

  Future<void> _loadDoctors() async {
    try {
      final doctors = await _service.doctors();
      if (mounted) setState(() => _doctors = doctors);
    } on ApiException {
      // Needed only when adding an appointment.
    }
  }

  Future<void> _load() async {
    final id = ++_requestId;
    setState(() {
      _loading = _items.isEmpty;
      _error = null;
    });
    try {
      final items = await _service.appointments(scope: _scope, today: DateTime.now());
      if (mounted && id == _requestId) setState(() => _items = items);
    } on ApiException catch (e) {
      if (mounted && id == _requestId) setState(() => _error = e.message);
    } catch (_) {
      if (mounted && id == _requestId) setState(() => _error = AppCopy.requestFailed);
    } finally {
      if (mounted && id == _requestId) setState(() => _loading = false);
    }
  }

  Future<void> _add() async {
    await _loadDoctors();
    if (!mounted) return;
    if (_doctors.isEmpty) {
      showToast(context, 'Add a doctor first (Health Hub → Doctors), then you can book appointments.', error: true);
      return;
    }
    final saved = await showAppointmentSheet(context, service: _service, doctors: _doctors);
    if (saved != null && mounted) {
      showToast(context, 'Appointment saved.');
      afterAppointmentChange(context, _service, wantsReminders: saved.remindDayBefore || saved.remindOnDay || saved.customReminderAt != null);
      _load();
    }
  }

  Future<void> _open(AppointmentRecord a) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => AppointmentDetailScreen(care: widget.care, appointmentId: a.id)),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    return SubPage(
      title: 'Appointments',
      floatingActionButton: PlumFab(onPressed: _add, tooltip: 'New appointment'),
      onRefresh: _load,
      children: [
        Row(
          children: [
            FilterPill(
              label: 'Upcoming',
              icon: Icons.event_available_outlined,
              selected: _scope == 'upcoming',
              onTap: () {
                _scope = 'upcoming';
                _load();
              },
            ),
            const SizedBox(width: 8),
            FilterPill(
              label: 'History',
              icon: Icons.history_rounded,
              selected: _scope == 'history',
              onTap: () {
                _scope = 'history';
                _load();
              },
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_loading && _items.isEmpty)
          const LoadingBlock()
        else if (_error != null && _items.isEmpty)
          ErrorBlock(message: _error!, onRetry: _load)
        else if (_items.isEmpty)
          EmptyStateCard(
            icon: _scope == 'upcoming' ? Icons.event_available_outlined : Icons.history_rounded,
            title: _scope == 'upcoming' ? 'No upcoming appointments' : 'No appointment history yet',
            message: _scope == 'upcoming'
                ? 'Book a visit or a follow-up and DoseCare will remind you the day before and on the day.'
                : 'Completed, cancelled and past appointments appear here.',
            actionLabel: _scope == 'upcoming' ? 'New appointment' : null,
            onAction: _scope == 'upcoming' ? _add : null,
          )
        else
          for (final a in _items) ...[
            RecordCard(
              icon: a.parentId != null ? Icons.event_repeat_rounded : Icons.event_note_outlined,
              title: a.doctorName ?? 'Doctor',
              subtitle: [a.whenLabel, if (a.reason != null && a.reason!.isNotEmpty) a.reason!].join(' • '),
              extra: [
                if (a.placeLabel.isNotEmpty) a.placeLabel,
                if (a.followUpDate != null) 'Follow-up ${a.followUpLabel}',
              ].join(' • '),
              trailing: StatusChip(label: appointmentStatusText(a, today), color: appointmentStatusColor(a, today)),
              onTap: () => _open(a),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}
