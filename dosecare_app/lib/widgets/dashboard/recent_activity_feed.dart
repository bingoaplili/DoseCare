import 'package:flutter/material.dart';
import '../../models/care_models.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_labels.dart';
import '../timeline_kind_style.dart';
import 'dashboard_card.dart';

/// "Recent Activity" feed built from the user's own timeline events, with
/// its own empty state.
class RecentActivityFeed extends StatelessWidget {
  final List<TimelineEvent> events;
  const RecentActivityFeed({super.key, required this.events});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.history_rounded, size: 20, color: AppColors.olive),
            const SizedBox(width: 6),
            Text('Recent Activity',
                style: AppTextStyles.jakarta(size: 18, weight: FontWeight.w700, color: AppColors.plum)),
          ],
        ),
        const SizedBox(height: 10),
        DashboardCard(
          radius: 26,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: events.isEmpty
              ? _empty()
              : Column(
                  children: [
                    for (var i = 0; i < events.length; i++) ...[
                      if (i > 0) const Divider(height: 1, color: AppColors.hairline),
                      _row(events[i], now),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _empty() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(color: AppColors.mutedFill, shape: BoxShape.circle),
              child: const Icon(Icons.inbox_outlined, size: 20, color: AppColors.mutedText),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text('Nothing to display yet. Medicines and prescriptions you add will appear here.',
                  style: AppTextStyles.interText(size: 13, height: 1.4)),
            ),
          ],
        ),
      );

  Widget _row(TimelineEvent e, DateTime now) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: e.kind.background, shape: BoxShape.circle),
            child: Icon(e.kind.icon, size: 19, color: e.kind.foreground),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.jakarta(size: 14, color: AppColors.plum)),
                if (e.subtitle.isNotEmpty) Text(e.subtitle, style: AppTextStyles.interText(size: 12.5)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(DateLabels.dayHeading(e.timestamp, now),
              style: AppTextStyles.jakarta(size: 11, weight: FontWeight.w500, color: AppColors.mutedText)),
        ],
      ),
    );
  }
}
