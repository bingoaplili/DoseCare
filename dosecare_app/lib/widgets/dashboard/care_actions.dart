import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import 'dashboard_card.dart';

/// Shortcut tiles. Each one opens a working sheet or tab.
class CareActions extends StatelessWidget {
  final VoidCallback onAddMedicine;
  final VoidCallback onAddPrescription;
  final VoidCallback onTimeline;
  final VoidCallback onAdherence;

  const CareActions({
    super.key,
    required this.onAddMedicine,
    required this.onAddPrescription,
    required this.onTimeline,
    required this.onAdherence,
  });

  @override
  Widget build(BuildContext context) {
    final items = <(String, IconData, Color, Color, VoidCallback)>[
      ('Medicine', Icons.add_rounded, AppColors.plum, AppColors.popcorn, onAddMedicine),
      ('Prescription', Icons.note_add_outlined, AppColors.mutedFill, AppColors.plum, onAddPrescription),
      ('Timeline', Icons.view_timeline_outlined, AppColors.popcornDeep, AppColors.popcornInk, onTimeline),
      ('Adherence', Icons.pie_chart_outline_rounded, AppColors.ceruleanTint, AppColors.ceruleanInk, onAdherence),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Care Actions',
                style: AppTextStyles.jakarta(size: 18, weight: FontWeight.w700, color: AppColors.plum)),
            Text('Shortcuts', style: AppTextStyles.jakarta(size: 12, color: AppColors.olive)),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: items[i].$5,
                  child: DashboardCard(
                    radius: 22,
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                    child: Column(children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(color: items[i].$3, shape: BoxShape.circle),
                        child: Icon(items[i].$2, size: 21, color: items[i].$4),
                      ),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(items[i].$1,
                            maxLines: 1,
                            style: AppTextStyles.jakarta(size: 12, color: AppColors.inkPlum)),
                      ),
                    ]),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
