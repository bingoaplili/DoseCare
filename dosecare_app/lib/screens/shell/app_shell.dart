import 'package:flutter/material.dart';
import '../../models/user.dart';
import '../../navigation/app_tab.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/app_bottom_nav.dart';
import '../../widgets/empty_state.dart';
import '../dashboard/today_tab.dart';

/// Holds the five primary tabs and the bottom navigation bar.
/// IndexedStack keeps each tab alive so switching tabs doesn't reload them.
class AppShell extends StatefulWidget {
  final AppUser user;
  const AppShell({super.key, required this.user});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = AppTab.today;

  void _select(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: IndexedStack(
        index: _index,
        children: [
          TodayTab(user: widget.user, onOpenTab: _select),
          const _TabPage(
            title: 'Medicines',
            icon: Icons.medication_outlined,
            heading: 'Your medicine cabinet is empty',
            message: 'Medicines you add through a prescription are listed here with their schedules.',
          ),
          const _TabPage(
            title: 'Timeline',
            icon: Icons.timeline_rounded,
            heading: 'Nothing on your timeline yet',
            message: 'Your daily doses — taken, upcoming and missed — appear here in order.',
          ),
          const _TabPage(
            title: 'Rx Stocks',
            icon: Icons.inventory_2_outlined,
            heading: 'No stock to track yet',
            message: 'Medicine quantities and refill estimates appear here once you have active medicines.',
          ),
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
