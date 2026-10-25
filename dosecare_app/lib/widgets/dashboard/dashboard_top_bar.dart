import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

/// Brand mark + "Today Intake" title, notifications bell, and a profile
/// avatar whose menu holds Log out (the Week 3 logout, kept working).
class DashboardTopBar extends StatelessWidget {
  final String initial;
  final VoidCallback onNotifications;
  final VoidCallback onLogout;

  const DashboardTopBar({
    super.key,
    required this.initial,
    required this.onNotifications,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.plum,
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(Icons.medication_rounded, color: AppColors.popcorn, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('DOSECARE',
                    style: AppTextStyles.jakarta(
                        size: 11, weight: FontWeight.w700, color: AppColors.olive, letterSpacing: 0.8)),
                Text('Today Intake',
                    style: AppTextStyles.jakarta(size: 18, weight: FontWeight.w700, color: AppColors.plum)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Notifications',
            onPressed: onNotifications,
            icon: const Icon(Icons.notifications_none_rounded, color: AppColors.plum),
          ),
          PopupMenuButton<String>(
            tooltip: 'Profile',
            color: AppColors.card,
            onSelected: (_) => onLogout(),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'logout', child: Text('Log Out')),
            ],
            child: CircleAvatar(
              radius: 17,
              backgroundColor: AppColors.popcornDeep,
              child: Text(initial,
                  style: AppTextStyles.jakarta(size: 14, weight: FontWeight.w700, color: AppColors.plum)),
            ),
          ),
        ],
      ),
    );
  }
}
