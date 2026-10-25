import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

class GreetingSection extends StatelessWidget {
  final String greeting;
  final String firstName;
  final String subtitle;

  const GreetingSection({
    super.key,
    required this.greeting,
    required this.firstName,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.wb_sunny_outlined,
                      size: 17, color: AppColors.olive),
                  const SizedBox(width: 4),
                  Text('DAILY ROUTINE',
                      style: AppTextStyles.jakarta(
                          size: 11,
                          weight: FontWeight.w700,
                          color: AppColors.olive,
                          letterSpacing: 0.9)),
                ],
              ),
              const SizedBox(height: 4),
              Text('$greeting,\n$firstName',
                  style: AppTextStyles.jakarta(
                      size: 28,
                      weight: FontWeight.w700,
                      color: AppColors.plum,
                      height: 1.2,
                      letterSpacing: -0.4)),
              const SizedBox(height: 4),
              Text(subtitle,
                  style: AppTextStyles.interText(
                      size: 14, color: AppColors.mutedText)),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          width: 48,
          height: 48,
          decoration: const BoxDecoration(
              color: AppColors.popcornDeep, shape: BoxShape.circle),
          child: const Icon(Icons.monitor_heart_outlined,
              color: AppColors.olive, size: 26),
        ),
      ],
    );
  }
}
