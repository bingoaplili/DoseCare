import 'dart:async';
import 'package:flutter/material.dart';
import '../../models/user.dart';
import '../../navigation/app_tab.dart';
import '../../services/auth_service.dart';
import '../../state/care_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/empty_state.dart';
import '../auth/login_screen.dart';
import '../../services/records_service.dart';
import '../../services/reminder_service.dart';
import '../../services/dose_notification_actions.dart';
import '../../services/dose_notification_service.dart';
import '../prescriptions/prescription_detail_screen.dart';
import '../reminders/alarm_screen.dart';
import '../../widgets/app_background.dart';
import '../hub/health_hub_tab.dart';
import '../dashboard/today_tab.dart';
import '../medicines/medicines_tab.dart';
import '../stocks/stocks_tab.dart';

/// Holds the five primary tabs and the bottom navigation bar.
/// IndexedStack keeps each tab alive so switching tabs doesn't reload them.
class AppShell extends StatefulWidget {
  final AppUser user;
  const AppShell({super.key, required this.user});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int _index = AppTab.today;

  /// Loads and shares the medicines, schedule and stock data with the tabs.
  final CareController _care = CareController();
  bool _signingOut = false;
  Timer? _doseSyncTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _care.addListener(_onCareChanged);
    _care.refresh();
    // Rebuild appointment reminders from the saved data (new phone, reinstall, edits elsewhere).
    ReminderService.instance.init().then((_) => ReminderService.instance.syncFromServer(RecordsService()));
    // Medicine notifications: rebuilt from the backend plan, which uses the ACTIVE (purchased) name.
    openPrescriptionRequest.addListener(_onOpenPrescription);
    openAlarmRequest.addListener(_onOpenAlarm);
    DoseNotificationService.instance.init().then((_) => DoseNotificationService.instance.syncFromServer());
  }

  void _scheduleDoseSync() {
    _doseSyncTimer?.cancel();
    _doseSyncTimer = Timer(const Duration(seconds: 2), () => DoseNotificationService.instance.syncFromServer());
  }

  bool _alarmOpen = false;

  /// The dose time arrived while the app is open, or the alarm notification was tapped.
  Future<void> _onOpenAlarm() async {
    final request = openAlarmRequest.value;
    if (request == null || !mounted || _alarmOpen) return;

    // Keep the request until iOS has fully brought the app to the foreground.
    if (request.playSound &&
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }

    openAlarmRequest.value = null;
    _alarmOpen = true;
    await Navigator.of(context).push(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => AlarmScreen(payload: request.payload, playSound: request.playSound)),
    );
    _alarmOpen = false;
    _care.refresh(); // Taken / Skip changed today's doses
  }

  /// A medicine notification was tapped: open the prescription it belongs to.
  void _onOpenPrescription() {
    final id = openPrescriptionRequest.value;
    if (id == null) return;
    openPrescriptionRequest.value = null;
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PrescriptionDetailScreen(care: _care, prescriptionId: id)),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _doseSyncTimer?.cancel();
    openPrescriptionRequest.removeListener(_onOpenPrescription);
    openAlarmRequest.removeListener(_onOpenAlarm);
    _care.removeListener(_onCareChanged);
    _care.dispose();
    super.dispose();
  }

  /// Reload when the app returns to the foreground (e.g. a new day began).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _care.refresh();
      ReminderService.instance.syncFromServer(RecordsService());
      _scheduleDoseSync();
      _onOpenAlarm();
    }
  }

  /// If the server no longer accepts the saved login, return to Login.
  void _onCareChanged() {
    if (!_care.sessionExpired) _scheduleDoseSync(); // a brand, schedule or prescription change updates the notifications
    if (_care.sessionExpired && !_signingOut) {
      _signingOut = true;
      _signOut();
    }
  }

  Future<void> _signOut() async {
    await AuthService().logout();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Your session has expired. Please log in again.')),
    );
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  void _select(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: AppBackground(
        variant: _index,
        child: IndexedStack(
        index: _index,
        children: [
          TodayTab(user: widget.user, onOpenTab: _select, care: _care),
          MedicinesTab(care: _care),
          const _TabPage(
            title: 'Timeline',
            icon: Icons.timeline_rounded,
            heading: 'Nothing on your timeline yet',
            message: 'Your daily doses — taken, upcoming and missed — appear here in order.',
          ),
          StocksTab(care: _care),
          HealthHubTab(user: widget.user, care: _care),
        ],
        ),
      ),
      bottomNavigationBar: AppBottomNav(currentIndex: _index, onTap: _select),
    );
  }
}

/// A primary tab that has no data yet: page title + calm empty state.
class _TabPage extends StatelessWidget {
  final String title;
  final IconData icon;
  final String heading;
  final String message;

  const _TabPage({
    required this.title,
    required this.icon,
    required this.heading,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 0),
              child: Text(title, style: AppTextStyles.pageHeading),
            ),
            Expanded(child: EmptyState(icon: icon, title: heading, message: message)),
          ],
        ),
    );
  }
}
