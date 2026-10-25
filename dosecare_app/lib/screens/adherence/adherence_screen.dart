import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_labels.dart';
import '../../widgets/adherence_ring.dart';
import '../../widgets/dashboard/dashboard_card.dart';
import '../../widgets/empty_state_card.dart';
import '../../widgets/stat_tile.dart';
import '../../widgets/tab_page.dart';

/// Adherence tab. Dose logging does not exist yet, so every figure here is
/// the true count (zero) or an em dash. No percentage is ever invented.
class AdherenceScreen extends StatelessWidget {
  const AdherenceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final days = [for (var i = 6; i >= 0; i--) now.subtract(Duration(days: i))];

    return TabPage(
      title: 'Adherence',
      subtitle: 'How consistently you take your doses',
      children: [
        DashboardCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('OVERALL',
                  style: AppTextStyles.jakarta(
                      size: 11, weight: FontWeight.w700, color: AppColors.olive, letterSpacing: 0.8)),
              Text('Dose completion',
                  style: AppTextStyles.jakarta(size: 18, weight: FontWeight.w700, color: AppColors.plum)),
              const SizedBox(height: 14),
              Row(
                children: [
                  const AdherenceRing(progress: null, size: 92),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      'No dose history to show yet. Your adherence will appear here once doses have been recorded.',
                      style: AppTextStyles.interText(size: 13.5, height: 1.45),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Row(
                children: [
                  Expanded(child: StatTile(label: 'TAKEN', value: '0', caption: 'Doses', background: AppColors.ceruleanTint, valueColor: AppColors.ceruleanInk)),
                  SizedBox(width: 8),
                  Expanded(child: StatTile(label: 'MISSED', value: '0', caption: 'Doses')),
                  SizedBox(width: 8),
                  Expanded(child: StatTile(label: 'SKIPPED', value: '0', caption: 'Doses')),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        DashboardCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.bar_chart_rounded, size: 20, color: AppColors.olive),
                  const SizedBox(width: 6),
                  Text('Last 7 days',
                      style: AppTextStyles.jakarta(size: 18, weight: FontWeight.w700, color: AppColors.plum)),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final d in days)
                    Column(
                      children: [
                        Container(
                          width: 12,
                          height: 72,
                          decoration: BoxDecoration(color: AppColors.mutedFill, borderRadius: BorderRadius.circular(8)),
                        ),
                        const SizedBox(height: 8),
                        Text(DateLabels.weekdayInitial(d),
                            style: AppTextStyles.jakarta(
                                size: 12,
                                color: d.day == now.day ? AppColors.plum : AppColors.mutedText,
                                weight: d.day == now.day ? FontWeight.w700 : FontWeight.w600)),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text('Daily completion will appear here once dose history is available.',
                  style: AppTextStyles.interText(size: 12.5)),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            const Icon(Icons.event_busy_outlined, size: 20, color: AppColors.olive),
            const SizedBox(width: 6),
            Text('Missed doses',
                style: AppTextStyles.jakarta(size: 18, weight: FontWeight.w700, color: AppColors.plum)),
          ],
        ),
        const SizedBox(height: 10),
        const EmptyStateCard(
          compact: true,
          icon: Icons.check_circle_outline_rounded,
          title: 'No missed doses recorded',
          message: 'Missed doses will appear here with their scheduled times.',
        ),
      ],
    );
  }
}
