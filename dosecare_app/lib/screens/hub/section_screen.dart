import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/empty_state.dart';

/// A secondary destination (opened from the Health Hub or a header icon)
/// that has no data yet: app bar with back button + empty state.
class SectionScreen extends StatelessWidget {
  final String title;
  final IconData icon;
  final String heading;
  final String message;

  const SectionScreen({
    super.key,
    required this.title,
    required this.icon,
    required this.heading,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        backgroundColor: AppColors.canvas,
        title: Text(title, style: AppTextStyles.sectionHeading),
      ),
      body: EmptyState(icon: icon, title: heading, message: message),
    );
  }
}
