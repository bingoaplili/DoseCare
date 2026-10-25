import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import 'auth_art.dart';
import 'auth_layout.dart';

/// Register's Chocolate Plum header panel: brand, onboarding headline,
/// supporting line and three small value chips.
class RegisterHeader extends StatelessWidget {
  const RegisterHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
      child: Container(
        width: double.infinity,
        color: AppColors.plum,
        child: Stack(
          children: [
            Positioned(
              top: -70,
              right: -60,
              child: Container(
                width: 210,
                height: 210,
                decoration: const BoxDecoration(
                    color: Color(0x14FFFBF5), shape: BoxShape.circle),
              ),
            ),
            Positioned(
              bottom: -80,
              left: -50,
              child: Container(
                width: 170,
                height: 170,
                decoration: const BoxDecoration(
                    color: Color(0x4D002C41), shape: BoxShape.circle),
              ),
            ),
            Positioned(
                top: topInset + 6, right: 8, child: const RegisterHeroArt()),
            Padding(
              padding: EdgeInsets.fromLTRB(24, topInset + 16, 24, 60),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AuthBrand(onDark: true),
                  const SizedBox(height: 52),
                  Text(
                    'Your care journey\nstarts here',
                    style: AppTextStyles.jakarta(
                      size: 31,
                      weight: FontWeight.w800,
                      color: AppColors.card,
                      letterSpacing: -0.6,
                      height: 1.14,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'One simple place to organize your medicines, prescriptions, and health routine.',
                    style: AppTextStyles.interText(
                        size: 14.5,
                        color: const Color(0xFFDBBFD1),
                        height: 1.5),
                  ),
                  const SizedBox(height: 18),
                  const Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _ValueChip(
                          icon: Icons.medication_outlined, label: 'Medicines'),
                      _ValueChip(
                          icon: Icons.description_outlined,
                          label: 'Prescriptions'),
                      _ValueChip(
                          icon: Icons.event_repeat_rounded,
                          label: 'Daily routine'),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ValueChip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _ValueChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0x1FFFFBF5),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0x2EFFFBF5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppColors.popcorn),
          const SizedBox(width: 6),
          Text(label,
              style: AppTextStyles.jakarta(size: 12, color: AppColors.card)),
        ],
      ),
    );
  }
}
