import 'package:flutter/material.dart';
import '../../models/dashboard_summary.dart';
import '../../models/user.dart';
import '../../navigation/app_navigator.dart';
import '../../navigation/app_tab.dart';
import '../../services/dashboard_service.dart';
import '../../state/care_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import 'dashboard_widgets.dart';

/// The "Today" tab: greeting, next dose, progress, schedule, quick
/// access and recent activity. Draws whatever DashboardService returns,
/// including the empty state of a brand-new account.
class TodayTab extends StatefulWidget {
  final AppUser user;
  final ValueChanged<int> onOpenTab;
  final DashboardService? service;

  /// When given, the tab shows live data from the backend and can mark
  /// doses as taken. Without it the tab falls back to [service].
  final CareController? care;

  const TodayTab({
    super.key,
    required this.user,
    required this.onOpenTab,
    this.service,
    this.care,
  });

  @override
  State<TodayTab> createState() => _TodayTabState();
}

class _TodayTabState extends State<TodayTab> {
  Future<DashboardSummary>? _future;

  @override
  void initState() {
    super.initState();
    if (widget.care == null) {
      _future = (widget.service ?? DashboardService()).loadSummary();
    }
  }

  Future<void> _markTaken(ScheduledDose dose) async {
    final error = await widget.care?.markDoseTaken(dose);
    if (error != null && mounted) _showMessage(error, isError: true);
  }

  Future<void> _log(ScheduledDose dose, String status) async {
    final error = await widget.care?.logDose(dose, status);
    if (error != null && mounted) _showMessage(error, isError: true);
  }

  Future<void> _undo(ScheduledDose dose) async {
    final error = await widget.care?.undoDose(dose);
    if (error != null && mounted) _showMessage(error, isError: true);
  }

  void _showMessage(String text, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text),
        backgroundColor: isError ? AppColors.error : null,
      ));
  }

  static const _days = [
    'MONDAY', 'TUESDAY', 'WEDNESDAY', 'THURSDAY', 'FRIDAY', 'SATURDAY', 'SUNDAY',
  ];
  static const _months = [
    'JANUARY', 'FEBRUARY', 'MARCH', 'APRIL', 'MAY', 'JUNE', 'JULY', 'AUGUST',
    'SEPTEMBER', 'OCTOBER', 'NOVEMBER', 'DECEMBER',
  ];

  String _dateLabel(DateTime now) =>
      '${_days[now.weekday - 1]}, ${_months[now.month - 1]} ${now.day}';

  String _greeting(DateTime now) {
    if (now.hour < 12) return 'Good morning';
    if (now.hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  String get _firstName {
    final parts = widget.user.fullName.trim().split(RegExp(r'\s+'));
    return parts.isEmpty ? '' : parts.first;
  }

  @override
  Widget build(BuildContext context) {
    final care = widget.care;
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        bottom: false,
        child: care != null
            ? ListenableBuilder(
                listenable: care,
                builder: (context, _) {
                  if (!care.hasLoaded && care.isLoading) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (!care.hasLoaded && care.errorMessage != null) {
                    return _LoadError(message: care.errorMessage!, onRetry: care.refresh);
                  }
                  return _buildContent(context, care.summary);
                },
              )
            : FutureBuilder<DashboardSummary>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  // The service never fails today; fall back to empty if it ever does.
                  final summary = snapshot.data ?? DashboardSummary.empty;
                  return _buildContent(context, summary);
                },
              ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, DashboardSummary s) {
    final now = DateTime.now();
    final noDoses = s.totalDoses == 0;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.xl + AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _dateLabel(now),
                          style: AppTextStyles.label.copyWith(
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.w700,
                            color: AppColors.cerulean,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${_greeting(now)}, $_firstName',
                          style: AppTextStyles.pageHeading.copyWith(color: AppColors.inkBlue),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "Let's take care of your health.",
                          style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  _HeaderButton(
                    tooltip: 'Notifications',
                    icon: Icons.notifications_rounded,
                    onPressed: () => AppNavigator.openNotifications(context),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  _HeaderButton(
                    tooltip: 'Adherence',
                    icon: Icons.insights_rounded,
                    onPressed: () => AppNavigator.openAdherence(context, widget.care ?? CareController()),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              NextDoseCard(dose: s.nextDose),
              const SizedBox(height: AppSpacing.md + 4),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: StatCard(
                        label: "TODAY'S PROGRESS",
                        icon: Icons.task_alt_rounded,
                        value: noDoses ? '—' : '${s.takenDoses} / ${s.totalDoses}',
                        caption: noDoses
                            ? 'No doses scheduled'
                            : '${(s.completion * 100).round()}% completed',
                        progress: noDoses ? null : s.completion,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md + 4),
                    Expanded(
                      child: StatCard(
                        label: 'ACTIVE MEDICINES',
                        icon: Icons.medication_rounded,
                        highlighted: true,
                        value: '${s.activeMedicineCount}',
                        caption: s.activeMedicineCount == 0
                            ? 'None added yet'
                            : 'Currently scheduled',
                      ),
                    ),
                  ],
                ),
              ),
              if (s.lowStockCount > 0) ...[
                const SizedBox(height: AppSpacing.md),
                RefillBanner(
                  count: s.lowStockCount,
                  onTap: () => widget.onOpenTab(AppTab.rxStocks),
                ),
              ],
              const SectionHeader("Today's schedule"),
              if (noDoses)
                const InfoCard(
                  icon: Icons.event_available_outlined,
                  message: 'Nothing is scheduled for today.',
                )
              else
                ...s.todaysDoses.map((d) => DoseTile(
                      dose: d,
                      onMarkTaken: widget.care == null || d.medicineId == null ? null : () => _markTaken(d),
                      onUndo: widget.care == null || d.doseLogId == null ? null : () => _undo(d),
                      onSkip: widget.care == null || d.medicineId == null ? null : () => _log(d, 'skipped'),
                      onMarkMissed: widget.care == null || d.medicineId == null ? null : () => _log(d, 'missed'),
                    )),
              const SectionHeader('Recent activity'),
              if (s.recentActivity.isEmpty)
                const InfoCard(
                  icon: Icons.history_rounded,
                  message: 'Your recent activity will show up here.',
                )
              else
                ...s.recentActivity.map((a) => ActivityTile(item: a)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown instead of the dashboard when the first load fails.
class _LoadError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _LoadError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 44, color: AppColors.textSecondary),
            const SizedBox(height: AppSpacing.md),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton(
              onPressed: onRetry,
              style: OutlinedButton.styleFrom(minimumSize: const Size(160, 48)),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Round, ivory header button with a Chocolate Plum icon.
class _HeaderButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  const _HeaderButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon, size: 22),
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.chocolatePlum,
        side: const BorderSide(color: AppColors.border),
        fixedSize: const Size(44, 44),
      ),
    );
  }
}
