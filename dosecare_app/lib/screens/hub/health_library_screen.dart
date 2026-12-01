import 'package:flutter/material.dart';
import '../../widgets/app_background.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/empty_state.dart';

/// Health Library: the specialty-based organizer (Neurology, Cardiology,
/// Endocrinology, ...). Each specialty folder will hold the same five
/// sections shown below. This screen shows that structure; there are no
/// folders yet, and nothing here is tappable.
class HealthLibraryScreen extends StatelessWidget {
  const HealthLibraryScreen({super.key});

  static const _sections = <_Section>[
    _Section(Icons.medical_services_outlined, 'Doctors'),
    _Section(Icons.event_note_outlined, 'Visits'),
    _Section(Icons.description_outlined, 'Prescriptions'),
    _Section(Icons.science_outlined, 'Lab Reports'),
    _Section(Icons.folder_copy_outlined, 'Records'),
  ];

  @override
  Widget build(BuildContext context) {
    return AppScaffold(variant: 2,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text('Health Library', style: AppTextStyles.sectionHeading),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              children: [
                const SizedBox(
                  height: 260,
                  child: EmptyState(
                    icon: Icons.folder_open_rounded,
                    title: 'No specialty folders yet',
                    message: 'Specialties such as Neurology, Cardiology or Endocrinology each get their own folder.',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Inside every specialty folder', style: AppTextStyles.bodyEmphasis),
                      const SizedBox(height: AppSpacing.sm + 4),
                      for (final s in _sections)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Icon(s.icon, size: 20, color: AppColors.cerulean),
                              const SizedBox(width: AppSpacing.md),
                              Text(s.label, style: AppTextStyles.body),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Section {
  final IconData icon;
  final String label;
  const _Section(this.icon, this.label);
}
