import 'package:flutter/material.dart';
import '../../models/dashboard_models.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

/// Informational refill banner.
class RefillAlertCard extends StatelessWidget {
  final RefillAlert alert;
  const RefillAlertCard({super.key, required this.alert});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0x80EFE2BE),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
                color: AppColors.popcornDeep, shape: BoxShape.circle),
            child: const Icon(Icons.notification_important_outlined,
                color: AppColors.popcornInk, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: Text('Refill Warning • ${alert.medicineName}',
                        style: AppTextStyles.jakarta(
                            size: 15,
                            weight: FontWeight.w700,
                            color: AppColors.popcornInk)),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                        color: const Color(0x99FFFBF5),
                        borderRadius: BorderRadius.circular(999)),
                    child: Text(alert.daysLeftLabel,
                        style: AppTextStyles.jakarta(
                            size: 10,
                            weight: FontWeight.w700,
                            color: AppColors.olive)),
                  ),
                ]),
                const SizedBox(height: 4),
                Text(alert.message,
                    style: AppTextStyles.interText(
                        size: 12.5,
                        color: const Color(0xFF4F462C),
                        height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
