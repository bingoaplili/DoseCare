import 'package:flutter/material.dart';
import '../../widgets/app_background.dart';
import '../../models/user.dart';
import '../../services/auth_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/app_button.dart';
import '../auth/login_screen.dart';

/// Account details and Log out (moved here from the old placeholder
/// dashboard's app bar so logout keeps working).
class SettingsScreen extends StatelessWidget {
  final AppUser user;
  const SettingsScreen({super.key, required this.user});

  Future<void> _logout(BuildContext context) async {
    await AuthService().logout();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final initial = user.fullName.trim().isEmpty
        ? '?'
        : user.fullName.trim()[0].toUpperCase();

    return AppScaffold(variant: 3,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text('Settings & Backup', style: AppTextStyles.sectionHeading),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: AppColors.chocolatePlum,
                      child: Text(
                        initial,
                        style: AppTextStyles.sectionHeading.copyWith(color: AppColors.popcorn),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(user.fullName, style: AppTextStyles.bodyEmphasis),
                          const SizedBox(height: 2),
                          Text(user.email, style: AppTextStyles.small),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppSecondaryButton(label: 'Log out', onPressed: () => _logout(context)),
            ],
          ),
        ),
      ),
    );
  }
}
