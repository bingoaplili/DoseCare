import 'package:flutter/material.dart';
import '../../models/care_models.dart';
import '../../state/care_store.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_labels.dart';
import '../../widgets/dashboard/dashboard_card.dart';
import '../../widgets/empty_state_card.dart';
import '../../widgets/tab_page.dart';
import '../../widgets/timeline_kind_style.dart';

/// Timeline tab: everything the user has recorded, grouped by day.
/// Built on [TimelineEvent], so appointments and other event types can be
/// added later without changing this screen.
class TimelineScreen extends StatelessWidget {
  final CareStore store;
  const TimelineScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final events = store.events;
        final now = DateTime.now();

        // Events are already newest-first; group them by calendar day.
        final groups = <DateTime, List<TimelineEvent>>{};
        for (final e in events) {
          final day = DateTime(e.timestamp.year, e.timestamp.month, e.timestamp.day);
          groups.putIfAbsent(day, () => []).add(e);
        }

        return TabPage(
          title: 'Timeline',
          subtitle: 'Your care history, in order',
          children: events.isEmpty
              ? const [
                  EmptyStateCard(
                    icon: Icons.view_timeline_outlined,
                    title: 'Nothing on your timeline yet',
                    message: 'Medicines and prescriptions you add will appear here, organized by date.',
                  ),
                ]
              : [
                  for (final entry in groups.entries) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10, top: 4),
                      child: Text(DateLabels.dayHeading(entry.key, now).toUpperCase(),
                          style: AppTextStyles.jakarta(
                              size: 11, weight: FontWeight.w700, color: AppColors.olive, letterSpacing: 0.9)),
                    ),
                    for (var i = 0; i < entry.value.length; i++)
                      _TimelineRow(event: entry.value[i], isLast: i == entry.value.length - 1),
                    const SizedBox(height: 8),
                  ],
                ],
        );
      },
    );
  }
}

class _TimelineRow extends StatelessWidget {
  final TimelineEvent event;
  final bool isLast;
  const _TimelineRow({required this.event, required this.isLast});

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 34,
            child: Column(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: event.kind.background, shape: BoxShape.circle),
                  child: Icon(event.kind.icon, size: 18, color: event.kind.foreground),
                ),
                if (!isLast)
                  Expanded(child: Center(child: Container(width: 2, color: AppColors.hairline))),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DashboardCard(
                radius: 22,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(event.title, style: AppTextStyles.jakarta(size: 15, color: AppColors.plum)),
                    if (event.subtitle.isNotEmpty)
                      Text(event.subtitle, style: AppTextStyles.interText(size: 13)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
