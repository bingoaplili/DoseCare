import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Circular progress ring. [progress] is 0..1, or null when there is no data
/// yet (shows an em dash instead of a made-up percentage).
class AdherenceRing extends StatelessWidget {
  final double? progress;
  final double size;
  const AdherenceRing({super.key, required this.progress, this.size = 80});

  @override
  Widget build(BuildContext context) {
    final p = progress;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(size: Size(size, size), painter: _RingPainter(p ?? 0)),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(p == null ? '—' : '${(p * 100).round()}%',
                  style: AppTextStyles.jakarta(
                      size: size * 0.21,
                      weight: FontWeight.w700,
                      color: AppColors.plum)),
              Text('ADHERED',
                  style: AppTextStyles.jakarta(
                      size: 8.5,
                      weight: FontWeight.w700,
                      color: AppColors.olive,
                      letterSpacing: 0.6)),
            ],
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  _RingPainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 7.0;
    final center = size.center(Offset.zero);
    final radius = (size.width - stroke) / 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = AppColors.mutedFill,
    );
    if (progress <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = AppColors.ceruleanInk,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress;
}
