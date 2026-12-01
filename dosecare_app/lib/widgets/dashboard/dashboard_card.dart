import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

/// Warm ivory "porcelain" card with hairline border and soft plum shadow.
class DashboardCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final double radius;
  final bool bordered;

  const DashboardCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.radius = 28,
    this.bordered = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: color ?? AppColors.card,
        borderRadius: BorderRadius.circular(radius),
        border: bordered ? Border.all(color: AppColors.hairline) : null,
        boxShadow: const [
          BoxShadow(color: Color(0x0F352331), blurRadius: 22, offset: Offset(0, 8)),
          BoxShadow(color: Color(0x0A352331), blurRadius: 3, offset: Offset(0, 1)),
        ],
      ),
      child: child,
    );
  }
}
