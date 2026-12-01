import 'package:flutter/material.dart';

import '../../models/records_models.dart';
import '../../models/user.dart';
import '../../navigation/app_navigator.dart';
import '../../services/api_service.dart';
import '../../services/records_service.dart';
import '../../state/care_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/dashboard/dashboard_card.dart';
import '../../widgets/record_card.dart';
import '../../widgets/section_header.dart';
import '../../widgets/tab_page.dart';
import '../doctors/appointments_screen.dart' show appointmentStatusColor, appointmentStatusText;

/// Health Hub: the fifth primary tab. Doctors, appointments and follow-ups come
/// first; every module that used to live behind the old top-right button is
/// still here, grouped by purpose.
class HealthHubTab extends StatefulWidget {
  final AppUser user;
  final CareController care;
  const HealthHubTab({super.key, required this.user, required this.care});

  @override
  State<HealthHubTab> createState() => _HealthHubTabState();
}

class _HealthHubTabState extends State<HealthHubTab> {
  final _records = RecordsService();
  List<AppointmentRecord> _upcoming = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadUpcoming();
    widget.care.addListener(_onCare);
  }

  int _seenVersion = -1;
  void _onCare() {
    if (widget.care.dataVersion != _seenVersion) _loadUpcoming();
  }

  @override
  void dispose() {
    widget.care.removeListener(_onCare);
    super.dispose();
  }

  Future<void> _loadUpcoming() async {
    _seenVersion = widget.care.dataVersion;
    try {
      final items = await _records.appointments(scope: 'upcoming', today: DateTime.now());
      if (mounted) {
        setState(() {
          _upcoming = items;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _go(Future<void> Function() open) async {
    await open();
    if (mounted) _loadUpcoming();
  }

  @override
  Widget build(BuildContext context) {
    final c = context;
    final care = widget.care;
    return TabPage(
      title: 'Health Hub',
      subtitle: 'Doctors, visits, records and more',
      children: [
        Row(
          children: [
            Expanded(child: _BigTile(icon: Icons.event_available_rounded, label: 'Appointments', onTap: () => _go(() => AppNavigator.openAppointments(c, care)))),
            const SizedBox(width: 10),
            Expanded(child: _BigTile(icon: Icons.medical_services_rounded, label: 'Doctors', onTap: () => _go(() => AppNavigator.openDoctors(c, care)))),
            const SizedBox(width: 10),
            Expanded(child: _BigTile(icon: Icons.document_scanner_rounded, label: 'Scan Rx', onTap: () => _go(() => AppNavigator.openScanner(c, care)))),
          ],
        ),
        AppSectionHeader(
          icon: Icons.event_note_rounded,
          title: 'Upcoming appointments',
          subtitle: 'Visits and follow-ups',
          trailing: TextButton(onPressed: () => _go(() => AppNavigator.openAppointments(c, care)), child: const Text('See all')),
        ),
        if (_loading)
          const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
        else if (_error != null && _upcoming.isEmpty)
          RecordCard(icon: Icons.cloud_off_rounded, title: "Couldn't load appointments", subtitle: _error, onTap: _loadUpcoming)
        else if (_upcoming.isEmpty)
          RecordCard(
            icon: Icons.event_available_outlined,
            title: 'No upcoming appointments',
            subtitle: 'Book a visit or a follow-up and get reminded.',
            trailing: const Icon(Icons.add_rounded, color: AppColors.plum),
            onTap: () => _go(() => AppNavigator.openAppointments(c, care)),
          )
        else
          for (final a in _upcoming.take(3)) ...[
            RecordCard(
              icon: a.parentId != null ? Icons.event_repeat_rounded : Icons.event_note_outlined,
              title: a.doctorName ?? 'Doctor',
              subtitle: [a.whenLabel, if (a.reason != null && a.reason!.isNotEmpty) a.reason!].join(' • '),
              extra: a.placeLabel,
              trailing: StatusChip(label: appointmentStatusText(a, DateTime.now()), color: appointmentStatusColor(a, DateTime.now())),
              onTap: () => _go(() => AppNavigator.openAppointment(c, care, a.id)),
            ),
            const SizedBox(height: 10),
          ],
        const AppSectionHeader(icon: Icons.groups_rounded, title: 'Care team', subtitle: 'Who looks after you'),
        _entry(Icons.event_available_outlined, 'Appointments & Follow-ups', 'Upcoming visits, history and reminders', () => AppNavigator.openAppointments(c, care)),
        _entry(Icons.medical_services_outlined, 'Doctors', 'Profiles, notes, visits and prescriptions', () => AppNavigator.openDoctors(c, care)),
        _entry(Icons.folder_open_rounded, 'Medical Fields', 'Specialty folders for all your records', () => AppNavigator.openMedicalFields(c, care)),
        const AppSectionHeader(icon: Icons.medication_liquid_rounded, title: 'Prescriptions & medicines'),
        _entry(Icons.document_scanner_outlined, 'Scan Prescription', 'Read a prescription photo, then review it', () => AppNavigator.openScanner(c, care)),
        _entry(Icons.description_outlined, 'Prescriptions & History', 'Saved prescriptions, photos and history', () => AppNavigator.openPrescriptions(c, care)),
        _entry(Icons.menu_book_outlined, 'Medicine Info & Search', 'Dosage, generics, brands and notes', () => AppNavigator.openMedicineInfo(c, care)),
        _entry(Icons.alarm_rounded, 'Medicine Reminders', 'Allow notifications and see what is coming up', () => AppNavigator.openMedicineReminders(c, care)),
        _entry(Icons.family_restroom_rounded, 'Family Sharing', 'Share your medicines, view-only', () => AppNavigator.openFamily(c)),
        const AppSectionHeader(icon: Icons.folder_copy_outlined, title: 'Records & activity'),
        _entry(Icons.science_outlined, 'Lab Reports & Records', 'Lab reports and documents by date and field', () => AppNavigator.openRecords(c)),
        _entry(Icons.history_rounded, 'Dose History', 'Taken, skipped and missed doses', () => AppNavigator.openDoseHistory(c, care)),
        _entry(Icons.notifications_none_rounded, 'Notification Center', 'Reminders, alerts and notices', () => AppNavigator.openNotifications(c)),
        const AppSectionHeader(icon: Icons.person_outline_rounded, title: 'Account'),
        _entry(Icons.admin_panel_settings_outlined, 'User Management & Permissions', 'Roles and access controls', () => AppNavigator.openUserManagement(c)),
        _entry(Icons.settings_outlined, 'Settings & Backup', 'Your account and data', () => AppNavigator.openSettings(c, widget.user)),
      ],
    );
  }

  Widget _entry(IconData icon, String title, String subtitle, Future<void> Function() open) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: RecordCard(
          icon: icon,
          title: title,
          subtitle: subtitle,
          trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.mutedText),
          onTap: () => _go(open),
        ),
      );
}

class _BigTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _BigTile({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: DashboardCard(
        radius: 24,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        child: Column(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppColors.plum, AppColors.chocolatePlum]),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: AppColors.popcorn, size: 24),
            ),
            const SizedBox(height: 8),
            Text(label, textAlign: TextAlign.center, style: AppTextStyles.jakarta(size: 13, weight: FontWeight.w700, color: AppColors.plum)),
          ],
        ),
      ),
    );
  }
}
