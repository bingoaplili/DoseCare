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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _care.addListener(_onCareChanged);
    _care.refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _care.removeListener(_onCareChanged);
    _care.dispose();
    super.dispose();
  }

  /// Reload when the app returns to the foreground (e.g. a new day began).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _care.refresh();
  }

  /// If the server no longer accepts the saved login, return to Login.
  void _onCareChanged() {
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
      body: IndexedStack(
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
          const _TabPage(
            title: 'Adherence',
            icon: Icons.insights_outlined,
            heading: 'No adherence data yet',
            message: 'Daily, weekly and monthly summaries appear here after you start logging doses.',
          ),
        ],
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
    return ColoredBox(
      color: AppColors.canvas,
      child: SafeArea(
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
      ),
    );
  }
}
