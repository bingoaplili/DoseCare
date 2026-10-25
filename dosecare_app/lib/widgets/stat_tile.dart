import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Small rounded stat block (label, big value, caption).
class StatTile extends StatelessWidget {
  final String label;
  final String value;
  final String caption;
  final Color background;
  final Color valueColor;

  const StatTile({
    super.key,
    required this.label,
    required this.value,
    required this.caption,
    this.background = AppColors.mutedFill,
    this.valueColor = AppColors.plum,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: BoxDecoration(
          color: background, borderRadius: BorderRadius.circular(18)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(label,
            style: AppTextStyles.jakarta(
                size: 9.5,
                weight: FontWeight.w700,
                color: AppColors.olive,
                letterSpacing: 0.5)),
        Text(value,
            style: AppTextStyles.jakarta(
                size: 24, weight: FontWeight.w700, color: valueColor)),
        Text(caption,
            style: AppTextStyles.jakarta(
                size: 10, weight: FontWeight.w600, color: AppColors.mutedText)),
      ]),
    );
  }
}
