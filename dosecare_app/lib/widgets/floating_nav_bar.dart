import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Floating pill-shaped bottom dock from the Stitch design.
class FloatingNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const FloatingNavBar(
      {super.key, required this.currentIndex, required this.onTap});

  static const labels = [
    'Today',
    'Medicines',
    'Timeline',
    'Rx Docs',
    'Adherence'
  ];
  static const _icons = [
    Icons.medication_outlined,
    Icons.vaccines_outlined,
    Icons.calendar_month_outlined,
    Icons.assignment_outlined,
    Icons.pie_chart_outline_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0xF2FFFBF5),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppColors.hairline),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x1F352331),
                  blurRadius: 32,
                  offset: Offset(0, 12)),
            ],
          ),
          child: Row(
            children: [
              for (var i = 0; i < labels.length; i++)
                Expanded(child: _item(i, i == currentIndex)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _item(int i, bool active) {
    final color = active ? AppColors.plum : AppColors.mutedText;
    return Semantics(
      button: true,
      selected: active,
      label: labels[i],
      child: Material(
        color: active ? AppColors.popcorn : Colors.transparent,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => onTap(i),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_icons[i], size: 22, color: color),
                const SizedBox(height: 2),
                Text(labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.jakarta(
                        size: 10.5,
                        weight: active ? FontWeight.w700 : FontWeight.w600,
                        color: color)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
