import 'package:flutter/material.dart';
import '../../widgets/app_background.dart';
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
    return AppScaffold(variant: 2,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(title, style: AppTextStyles.sectionHeading),
      ),
      body: EmptyState(icon: icon, title: heading, message: message),
    );
  }
}
