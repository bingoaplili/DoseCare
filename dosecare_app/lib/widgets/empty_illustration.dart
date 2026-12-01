import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Small illustration for empty states: layered circles, a plum icon tile and
/// a few floating capsule / cross / dot accents (existing palette only).
class EmptyIllustration extends StatelessWidget {
  final IconData icon;
  final double size;

  const EmptyIllustration({super.key, required this.icon, this.size = 128});

  @override
  Widget build(BuildContext context) {
    final s = size;
    return SizedBox(
      width: s,
      height: s * .9,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Container(
            width: s * .9,
            height: s * .9,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.popcorn,
              border: Border.all(color: AppColors.popcornDeep, width: 2),
            ),
          ),
          Container(
            width: s * .62,
            height: s * .62,
            decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.ceruleanTint.withAlpha(150)),
          ),
          Positioned(right: s * .02, top: s * .06, child: _dot(AppColors.dustyRose.withAlpha(170), s * .16)),
          Positioned(left: s * .04, bottom: s * .1, child: _dot(AppColors.aquaSplash.withAlpha(150), s * .11)),
          Positioned(left: s * .02, top: s * .16, child: Transform.rotate(angle: -.5, child: _capsule(s * .3))),
          Positioned(right: s * .06, bottom: s * .06, child: Icon(Icons.add_rounded, size: s * .2, color: AppColors.olive.withAlpha(150))),
          Container(
            width: s * .5,
            height: s * .5,
            decoration: BoxDecoration(
              color: AppColors.plum,
              borderRadius: BorderRadius.circular(s * .18),
              boxShadow: const [BoxShadow(color: Color(0x33352331), blurRadius: 14, offset: Offset(0, 6))],
            ),
            child: Icon(icon, color: AppColors.popcorn, size: s * .26),
          ),
        ],
      ),
    );
  }

  Widget _dot(Color c, double d) => Container(width: d, height: d, decoration: BoxDecoration(color: c, shape: BoxShape.circle));

  Widget _capsule(double w) => Container(
        width: w,
        height: w * .38,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(w),
          gradient: LinearGradient(colors: [
            AppColors.dustyRose.withAlpha(190),
            AppColors.dustyRose.withAlpha(190),
            AppColors.card,
            AppColors.card,
          ], stops: const [0, .5, .5, 1]),
          border: Border.all(color: AppColors.dustyRose.withAlpha(190), width: 1.5),
        ),
      );
}
