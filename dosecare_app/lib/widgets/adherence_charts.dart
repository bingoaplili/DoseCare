import 'package:flutter/material.dart';

import '../models/adherence_models.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// How well a percentage is doing: a label, a colour and a short message.
class AdherenceLevel {
  final String label;
  final Color color;
  final String message;
  const AdherenceLevel(this.label, this.color, this.message);

  static AdherenceLevel of(double? percent) {
    if (percent == null) {
      return const AdherenceLevel('No data yet', AppColors.mutedText, 'Log your doses and your adherence will appear here.');
    }
    if (percent >= 90) {
      return const AdherenceLevel('Excellent', AppColors.success, 'You are taking almost every dose on schedule. Keep it up.');
    }
    if (percent >= 75) {
      return const AdherenceLevel('Good', AppColors.cerulean, 'Most doses are on schedule. A little more consistency will help.');
    }
    if (percent >= 50) {
      return const AdherenceLevel('Fair', AppColors.warning, 'A fair number of doses are being missed. Reminders can help.');
    }
    return const AdherenceLevel('Needs attention', AppColors.error, 'Many doses are being missed. Consider talking to your doctor.');
  }
}

/// One bar per point (a day, a week or a month). Bar height is the
/// adherence percentage; a period with no scheduled doses shows a small
/// grey stub instead of an invented 0%.
class AdherenceBarChart extends StatelessWidget {
  final List<AdherencePoint> points;
  final double barAreaHeight;

  const AdherenceBarChart({super.key, required this.points, this.barAreaHeight = 130});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: barAreaHeight + 48,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final p in points)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  SizedBox(
                    height: 16,
                    child: points.length <= 8 && p.counts.percent != null
                        ? FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(p.counts.percentLabel,
                                style: AppTextStyles.jakarta(size: 10.5, weight: FontWeight.w700, color: AppColors.plum)),
                          )
                        : null,
                  ),
                  const SizedBox(height: 4),
                  _bar(p),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 16,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(p.label, style: AppTextStyles.jakarta(size: 11, weight: FontWeight.w600, color: AppColors.mutedText)),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _bar(AdherencePoint p) {
    final percent = p.counts.percent;
    final height = percent == null ? 4.0 : (barAreaHeight * percent / 100).clamp(6.0, barAreaHeight);
    final color = percent == null ? AppColors.mutedFill : AdherenceLevel.of(percent).color;
    return Tooltip(
      message: percent == null
          ? '${p.label}: no doses scheduled'
          : '${p.label}: ${p.counts.taken} of ${p.counts.scheduled} taken',
      child: Container(
        width: points.length > 8 ? 10 : 18,
        height: height,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
      ),
    );
  }
}

/// Line chart of daily adherence (gaps where nothing was scheduled).
class AdherenceLineChart extends StatelessWidget {
  final List<AdherencePoint> points;
  final double height;

  const AdherenceLineChart({super.key, required this.points, this.height = 150});

  String _edgeLabel(int index) {
    if (index < 0 || index >= points.length) return '';
    final d = points[index].start;
    return '${d.month}/${d.day}';
  }

  @override
  Widget build(BuildContext context) {
    final labelStyle = AppTextStyles.jakarta(size: 11, weight: FontWeight.w600, color: AppColors.mutedText);
    return Column(
      children: [
        SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _LinePainter(
              values: [for (final p in points) p.counts.percent],
              lineColor: AppColors.plum,
              fillColor: AppColors.cerulean.withAlpha(46),
              gridColor: AppColors.hairline,
              labelStyle: labelStyle,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.only(left: 30),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(_edgeLabel(0), style: labelStyle),
              Text(_edgeLabel(points.length ~/ 2), style: labelStyle),
              Text(_edgeLabel(points.length - 1), style: labelStyle),
            ],
          ),
        ),
      ],
    );
  }
}

class _LinePainter extends CustomPainter {
  final List<double?> values;
  final Color lineColor;
  final Color fillColor;
  final Color gridColor;
  final TextStyle labelStyle;

  _LinePainter({
    required this.values,
    required this.lineColor,
    required this.fillColor,
    required this.gridColor,
    required this.labelStyle,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const left = 30.0;
    const top = 8.0;
    const bottom = 8.0;
    final width = size.width - left - 6;
    final height = size.height - top - bottom;
    if (width <= 0 || height <= 0) return;

    double yFor(double percent) => top + height * (1 - percent / 100);

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (final v in const [0, 50, 100]) {
      final y = yFor(v.toDouble());
      canvas.drawLine(Offset(left, y), Offset(size.width, y), gridPaint);
      final tp = TextPainter(
        text: TextSpan(text: '$v%', style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }

    final count = values.length;
    if (count == 0) return;
    final dx = count <= 1 ? 0.0 : width / (count - 1);

    final linePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fillPaint = Paint()..color = fillColor;
    final dotPaint = Paint()..color = lineColor;

    final segments = <List<Offset>>[];
    var current = <Offset>[];
    for (var i = 0; i < count; i++) {
      final v = values[i];
      if (v == null) {
        if (current.isNotEmpty) segments.add(current);
        current = <Offset>[];
      } else {
        current.add(Offset(left + dx * i, yFor(v)));
      }
    }
    if (current.isNotEmpty) segments.add(current);

    final baseline = yFor(0);
    for (final segment in segments) {
      if (segment.length >= 2) {
        final line = Path()..moveTo(segment.first.dx, segment.first.dy);
        for (final point in segment.skip(1)) {
          line.lineTo(point.dx, point.dy);
        }
        final area = Path.from(line)
          ..lineTo(segment.last.dx, baseline)
          ..lineTo(segment.first.dx, baseline)
          ..close();
        canvas.drawPath(area, fillPaint);
        canvas.drawPath(line, linePaint);
      }
      for (final point in segment) {
        canvas.drawCircle(point, segment.length > 12 ? 2.2 : 3.4, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => true;
}
