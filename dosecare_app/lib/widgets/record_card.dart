import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'dashboard/dashboard_card.dart';

/// The standard list card of the record screens: round icon tile, title,
/// subtitle lines and an optional trailing widget. Tappable when [onTap] is set.
class RecordCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? extra;
  final Widget? trailing;
  final VoidCallback? onTap;

  const RecordCard({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.extra,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: AppColors.popcornDeep, borderRadius: BorderRadius.circular(16)),
            child: Icon(icon, color: AppColors.plum, size: 23),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.jakarta(size: 16, color: AppColors.plum)),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.interText(size: 13, color: AppColors.inkPlum)),
                if (extra != null && extra!.isNotEmpty)
                  Text(extra!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.interText(size: 12.5)),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
    return DashboardCard(
      radius: 26,
      padding: EdgeInsets.zero,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}

/// Small coloured pill (status, counts).
class StatusChip extends StatelessWidget {
  final String label;
  final Color color;

  const StatusChip({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Color.alphaBlend(color.withAlpha(36), AppColors.card),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label, style: AppTextStyles.small.copyWith(color: color, fontWeight: FontWeight.w700)),
    );
  }
}

/// Section title used inside detail screens.
class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;

  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10, left: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(text, style: AppTextStyles.jakarta(size: 16, weight: FontWeight.w700, color: AppColors.plum)),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// "Label  value" row for detail cards. Hidden when [value] is empty.
class DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? value;

  const DetailRow({super.key, required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    if (value == null || value!.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: AppColors.cerulean),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppTextStyles.small),
                Text(value!, style: AppTextStyles.interText(size: 14.5, color: AppColors.inkPlum, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
