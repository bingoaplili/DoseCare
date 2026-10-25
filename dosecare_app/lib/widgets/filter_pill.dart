import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Pill-shaped selectable chip (filters and form-type selection).
class FilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  const FilterPill(
      {super.key,
      required this.label,
      required this.selected,
      required this.onTap,
      this.icon});

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.card : AppColors.plum;
    return Material(
      color: selected ? AppColors.plum : AppColors.card,
      shape: StadiumBorder(
          side: BorderSide(
              color: selected ? AppColors.plum : AppColors.hairline)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 6)
            ],
            Text(label, style: AppTextStyles.jakarta(size: 13, color: fg)),
          ]),
        ),
      ),
    );
  }
}
