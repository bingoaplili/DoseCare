import 'package:flutter/material.dart';
import '../../widgets/app_background.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/empty_state_card.dart';

/// Notification centre. No notification source exists yet, so it shows a
/// calm empty state rather than any invented alerts.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AppScaffold(variant: 2,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        centerTitle: false,
        title: Text('Notifications',
            style: AppTextStyles.jakarta(size: 22, weight: FontWeight.w700, color: AppColors.plum)),
      ),
      body: ListView(
        primary: false,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: const [
          EmptyStateCard(
            icon: Icons.notifications_none_rounded,
            title: "You're all caught up",
            message: 'You have no notifications at the moment.',
          ),
        ],
      ),
    );
  }
}
