import 'package:flutter/material.dart';
import '../../models/dashboard_models.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../adherence_ring.dart';
import '../stat_tile.dart';
import 'dashboard_card.dart';

/// Today's adherence ring + Total / Taken / Left tiles.
class IntakeOverviewCard extends StatelessWidget {
  final DashboardSummary summary;
  final String dateLabel;

  const IntakeOverviewCard(
      {super.key, required this.summary, required this.dateLabel});

  @override
  Widget build(BuildContext context) {
    return DashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("TODAY'S ADHERENCE",
                        style: AppTextStyles.jakarta(
                            size: 11,
                            weight: FontWeight.w700,
                            color: AppColors.olive,
                            letterSpacing: 0.8)),
                    Text('Intake Overview',
                        style: AppTextStyles.jakarta(
                            size: 18,
                            weight: FontWeight.w700,
                            color: AppColors.plum)),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                    color: AppColors.mutedFill,
                    borderRadius: BorderRadius.circular(999)),
                child: Text(dateLabel,
                    style: AppTextStyles.jakarta(
                        size: 12, color: AppColors.mutedText)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              AdherenceRing(
                  progress: summary.total == 0 ? null : summary.percent / 100),
              const SizedBox(width: 12),
              Expanded(
                  child: StatTile(
                      label: 'TOTAL',
                      value: '${summary.total}',
                      caption: 'Doses')),
              const SizedBox(width: 8),
              Expanded(
                child: StatTile(
                  label: 'TAKEN',
                  value: '${summary.taken}',
                  caption: 'Logged',
                  background: AppColors.ceruleanTint,
                  valueColor: AppColors.ceruleanInk,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                  child: StatTile(
                      label: 'LEFT',
                      value: '${summary.left}',
                      caption: 'Upcoming')),
            ],
          ),
        ],
      ),
    );
  }
}
