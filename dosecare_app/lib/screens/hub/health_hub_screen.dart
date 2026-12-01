import 'package:flutter/material.dart';
import '../../models/user.dart';
import '../../navigation/app_navigator.dart';
import '../../state/care_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';

/// "More" area: entry point to every module that isn't a bottom tab.
class HealthHubScreen extends StatelessWidget {
  final AppUser user;
  final CareController care;
  const HealthHubScreen({super.key, required this.user, required this.care});

  @override
  Widget build(BuildContext context) {
    final entries = <_HubEntry>[
      _HubEntry(
        icon: Icons.menu_book_outlined,
        title: 'Medicine Info & Search',
        subtitle: 'Dosage, form, category and notes',
        onTap: () => AppNavigator.openMedicineInfo(context, care),
      ),
      _HubEntry(
        icon: Icons.description_outlined,
        title: 'Prescriptions & History',
        subtitle: 'Saved prescriptions, photos and history',
        onTap: () => AppNavigator.openPrescriptions(context, care),
      ),
      _HubEntry(
        icon: Icons.medical_services_outlined,
        title: 'Doctors',
        subtitle: 'Profiles, visits and prescriptions',
        onTap: () => AppNavigator.openDoctors(context, care),
      ),
      _HubEntry(
        icon: Icons.folder_open_rounded,
        title: 'Medical Fields',
        subtitle: 'Specialty folders for all your records',
        onTap: () => AppNavigator.openMedicalFields(context, care),
      ),
      _HubEntry(
        icon: Icons.science_outlined,
        title: 'Lab Reports & Records',
        subtitle: 'Lab reports and documents by date and field',
        onTap: () => AppNavigator.openRecords(context),
      ),
      _HubEntry(
        icon: Icons.history_rounded,
        title: 'Dose History',
        subtitle: 'Taken, skipped and missed doses',
        onTap: () => AppNavigator.openDoseHistory(context, care),
      ),
      _HubEntry(
        icon: Icons.notifications_none_rounded,
        title: 'Notification Center',
        subtitle: 'Reminders, alerts and notices',
        onTap: () => AppNavigator.openNotifications(context),
      ),
      _HubEntry(
        icon: Icons.admin_panel_settings_outlined,
        title: 'User Management & Permissions',
        subtitle: 'Roles and access controls',
        onTap: () => AppNavigator.openUserManagement(context),
      ),
      _HubEntry(
        icon: Icons.settings_outlined,
        title: 'Settings & Backup',
        subtitle: 'Your account and data',
        onTap: () => AppNavigator.openSettings(context, user),
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        title: Text('Health Hub', style: AppTextStyles.sectionHeading),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView.separated(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            itemCount: entries.length,
            separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm + 4),
            itemBuilder: (_, i) => entries[i],
          ),
        ),
      ),
    );
  }
}

class _HubEntry extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _HubEntry({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: AppColors.popcorn,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: AppColors.chocolatePlum, size: 22),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTextStyles.bodyEmphasis),
                    const SizedBox(height: 2),
                    Text(subtitle, style: AppTextStyles.small),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
