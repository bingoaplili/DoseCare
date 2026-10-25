import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'dashboard/dashboard_card.dart';

/// One empty-state style for the whole app. [compact] gives a small inline
/// version for sections inside a page.
class EmptyStateCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool compact;
  final IconData actionIcon;

  const EmptyStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.compact = false,
    this.actionIcon = Icons.add_rounded,
  });

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return DashboardCard(
        radius: 26,
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                  color: AppColors.popcornDeep, shape: BoxShape.circle),
              child: Icon(icon, color: AppColors.plum, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: AppTextStyles.jakarta(
                          size: 15,
                          weight: FontWeight.w700,
                          color: AppColors.plum)),
                  const SizedBox(height: 2),
                  Text(message,
                      style: AppTextStyles.interText(size: 13, height: 1.4)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return DashboardCard(
      radius: 32,
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
      child: Column(
        children: [
          SizedBox(
            width: 120,
            height: 110,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                    width: 110,
                    height: 110,
                    decoration: const BoxDecoration(
                        color: AppColors.popcorn, shape: BoxShape.circle)),
                Positioned(
                    right: 4,
                    top: 6,
                    child: Container(
                        width: 28,
                        height: 28,
                        decoration: const BoxDecoration(
                            color: AppColors.ceruleanTint,
                            shape: BoxShape.circle))),
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                      color: AppColors.plum,
                      borderRadius: BorderRadius.circular(24)),
                  child: Icon(icon, color: AppColors.popcorn, size: 34),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(title,
              textAlign: TextAlign.center,
              style: AppTextStyles.jakarta(
                  size: 20, weight: FontWeight.w700, color: AppColors.plum)),
          const SizedBox(height: 8),
          Text(message,
              textAlign: TextAlign.center,
              style: AppTextStyles.interText(size: 14, height: 1.5)),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: onAction,
              icon: Icon(actionIcon, size: 20),
              label: Text(actionLabel!),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.plum,
                foregroundColor: AppColors.card,
                minimumSize: const Size(0, 50),
                padding: const EdgeInsets.symmetric(horizontal: 24),
                shape: const StadiumBorder(),
                elevation: 0,
                textStyle: AppTextStyles.jakarta(size: 14),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
