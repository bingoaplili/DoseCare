import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

/// Two-tone capsule with a soft highlight. Built from plain widgets, so no
/// image assets or packages are needed.
class AuthCapsule extends StatelessWidget {
  final double width;
  final double height;
  final double angle; // radians
  final Color start;
  final Color end;
  final bool shadow;

  const AuthCapsule({
    super.key,
    required this.width,
    required this.height,
    required this.angle,
    required this.start,
    required this.end,
    this.shadow = true,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(height / 2);
    return Transform.rotate(
      angle: angle,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: shadow
              ? const [BoxShadow(color: Color(0x29352331), blurRadius: 18, offset: Offset(0, 8))]
              : null,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Stack(
            children: [
              Row(
                children: [
                  Expanded(child: ColoredBox(color: start)),
                  Expanded(child: ColoredBox(color: end)),
                ],
              ),
              Positioned(
                left: height * 0.4,
                top: height * 0.17,
                child: Container(
                  width: width * 0.26,
                  height: height * 0.13,
                  decoration: BoxDecoration(
                    color: const Color(0x4DFFFFFF),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Login hero: an organizer card layered with capsules and a check badge.
class LoginHeroArt extends StatelessWidget {
  const LoginHeroArt({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 224,
      height: 136,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 4,
            top: 22,
            child: Transform.rotate(angle: -0.1, child: const _MiniOrganizerCard()),
          ),
          Positioned(
            right: 2,
            top: 10,
            child: AuthCapsule(
              width: 132,
              height: 48,
              angle: 0.62,
              start: AppColors.plum,
              end: AppColors.cerulean,
            ),
          ),
          Positioned(
            left: 52,
            bottom: 2,
            child: AuthCapsule(
              width: 76,
              height: 28,
              angle: -0.42,
              start: AppColors.popcorn,
              end: AppColors.plum,
            ),
          ),
          Positioned(
            right: 40,
            bottom: 4,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.card,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.hairline),
                boxShadow: const [BoxShadow(color: Color(0x1F352331), blurRadius: 12, offset: Offset(0, 4))],
              ),
              child: const Icon(Icons.check_rounded, color: AppColors.cerulean, size: 22),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniOrganizerCard extends StatelessWidget {
  const _MiniOrganizerCard();

  Widget _bar(double w, double h, Color c) => Container(
        width: w,
        height: h,
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(99)),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 120,
      height: 92,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.hairline),
        boxShadow: const [BoxShadow(color: Color(0x1A352331), blurRadius: 22, offset: Offset(0, 8))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _bar(52, 8, AppColors.popcornDeep),
          const SizedBox(height: 8),
          _bar(76, 6, AppColors.mutedFill),
          const Spacer(),
          Row(
            children: [
              _bar(22, 11, AppColors.plum),
              const SizedBox(width: 6),
              _bar(22, 11, AppColors.cerulean),
              const SizedBox(width: 6),
              _bar(22, 11, AppColors.mutedFill),
            ],
          ),
        ],
      ),
    );
  }
}

/// Register hero art, designed to sit on the Chocolate Plum header panel.
class RegisterHeroArt extends StatelessWidget {
  const RegisterHeroArt({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      height: 100,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: 6,
            bottom: 2,
            child: Transform.rotate(
              angle: 0.14,
              child: Container(
                width: 80,
                height: 60,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0x1FFFFBF5),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0x33FFFBF5)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 34,
                      height: 6,
                      decoration: BoxDecoration(color: const Color(0x66FFFBF5), borderRadius: BorderRadius.circular(99)),
                    ),
                    const Spacer(),
                    const Icon(Icons.check_circle_rounded, size: 18, color: AppColors.cerulean),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 4,
            top: 8,
            child: AuthCapsule(
              width: 116,
              height: 42,
              angle: -0.5,
              start: AppColors.popcorn,
              end: AppColors.cerulean,
            ),
          ),
          Positioned(
            right: 0,
            top: 6,
            child: AuthCapsule(
              width: 66,
              height: 26,
              angle: 0.5,
              start: AppColors.card,
              end: AppColors.popcornDeep,
            ),
          ),
        ],
      ),
    );
  }
}
