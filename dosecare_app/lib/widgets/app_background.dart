import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Page background for DoseCare: the warm cream canvas with a soft gradient
/// and a very quiet decorative layer (organic blobs, a dot grid, curved lines
/// and tiny medical glyphs such as capsules, crosses and drops).
///
/// Only existing [AppColors] are used, always at low opacity. The pattern sits
/// BEHIND the content, ignores touches and never changes size, so it cannot
/// affect readability or hit-testing. [variant] (0-3) rearranges the pattern so
/// neighbouring screens do not look identical.
class AppBackground extends StatelessWidget {
  final Widget child;
  final int variant;

  const AppBackground({super.key, required this.child, this.variant = 0});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                AppColors.canvas,
                Color.alphaBlend(AppColors.popcorn.withAlpha(70), AppColors.canvas),
              ],
            ),
          ),
        ),
        DecorativePattern(variant: variant),
        child,
      ],
    );
  }
}

/// A Scaffold on top of [AppBackground]. Drop-in replacement for `Scaffold`
/// (same parameters) so a screen only has to change one word.
class AppScaffold extends StatelessWidget {
  final PreferredSizeWidget? appBar;
  final Widget? body;
  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;
  final int variant;

  const AppScaffold({
    super.key,
    this.appBar,
    this.body,
    this.floatingActionButton,
    this.bottomNavigationBar,
    this.variant = 0,
  });

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      variant: variant,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: appBar,
        body: body,
        floatingActionButton: floatingActionButton,
        bottomNavigationBar: bottomNavigationBar,
      ),
    );
  }
}

/// The decorative layer alone (e.g. to put behind a card header).
class DecorativePattern extends StatelessWidget {
  final int variant;
  const DecorativePattern({super.key, this.variant = 0});

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(painter: _PatternPainter(variant % 4)),
        ),
      ),
    );
  }
}

enum _Glyph { capsule, cross, drop, ring, pill }

class _Spot {
  final double x, y, size, turns;
  final _Glyph glyph;
  final Color color;
  const _Spot(this.x, this.y, this.glyph, this.size, this.turns, this.color);
}

class _PatternPainter extends CustomPainter {
  final int variant;
  const _PatternPainter(this.variant);

  // Glyph opacity stays between ~7% and ~11%.
  static const int _a = 24;

  List<_Spot> get _spots {
    final plum = AppColors.plum.withAlpha(_a);
    final olive = AppColors.olive.withAlpha(_a + 2);
    final aqua = AppColors.aquaSplash.withAlpha(_a + 8);
    final rose = AppColors.dustyRose.withAlpha(_a + 14);
    final blue = AppColors.cerulean.withAlpha(_a + 4);
    final sets = <List<_Spot>>[
      [
        _Spot(.86, .07, _Glyph.capsule, 34, .12, rose),
        _Spot(.08, .16, _Glyph.cross, 20, 0, aqua),
        _Spot(.92, .33, _Glyph.ring, 18, 0, plum),
        _Spot(.05, .46, _Glyph.drop, 22, .05, blue),
        _Spot(.88, .58, _Glyph.pill, 28, -.1, olive),
        _Spot(.12, .72, _Glyph.capsule, 30, -.15, aqua),
        _Spot(.9, .86, _Glyph.cross, 22, .1, rose),
        _Spot(.2, .95, _Glyph.ring, 16, 0, olive),
      ],
      [
        _Spot(.1, .06, _Glyph.pill, 28, .1, aqua),
        _Spot(.9, .14, _Glyph.cross, 22, 0, rose),
        _Spot(.06, .38, _Glyph.capsule, 32, .2, olive),
        _Spot(.93, .47, _Glyph.drop, 22, -.05, blue),
        _Spot(.1, .62, _Glyph.ring, 20, 0, plum),
        _Spot(.88, .74, _Glyph.capsule, 34, -.12, aqua),
        _Spot(.14, .88, _Glyph.cross, 18, .08, rose),
        _Spot(.82, .96, _Glyph.pill, 24, .1, olive),
      ],
      [
        _Spot(.84, .05, _Glyph.drop, 24, 0, aqua),
        _Spot(.07, .12, _Glyph.capsule, 30, -.1, rose),
        _Spot(.94, .28, _Glyph.pill, 26, .15, olive),
        _Spot(.05, .5, _Glyph.cross, 22, .1, blue),
        _Spot(.9, .62, _Glyph.ring, 18, 0, rose),
        _Spot(.1, .78, _Glyph.drop, 22, .05, plum),
        _Spot(.86, .9, _Glyph.capsule, 32, .1, aqua),
      ],
      [
        _Spot(.12, .05, _Glyph.cross, 20, .1, olive),
        _Spot(.88, .1, _Glyph.pill, 30, -.1, aqua),
        _Spot(.05, .3, _Glyph.ring, 18, 0, rose),
        _Spot(.92, .4, _Glyph.capsule, 32, .1, plum),
        _Spot(.07, .6, _Glyph.pill, 26, .15, blue),
        _Spot(.9, .7, _Glyph.drop, 22, 0, rose),
        _Spot(.15, .9, _Glyph.capsule, 30, -.1, olive),
      ],
    ];
    return sets[variant];
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width, h = size.height;
    final shortest = math.min(w, h);

    // 1. Soft organic blobs in the brand colours.
    void blob(double cx, double cy, double rx, double ry, double turns, Color c) {
      canvas.save();
      canvas.translate(cx * w, cy * h);
      canvas.rotate(turns * math.pi * 2);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2), Paint()..color = c);
      canvas.restore();
    }

    final aqua = AppColors.aquaSplash.withAlpha(20);
    final rose = AppColors.dustyRose.withAlpha(26);
    final sun = AppColors.popcornDeep.withAlpha(120);
    switch (variant) {
      case 0:
        blob(.98, .02, shortest * .5, shortest * .38, .08, aqua);
        blob(.0, .98, shortest * .55, shortest * .4, -.06, rose);
        blob(.0, .42, shortest * .22, shortest * .3, .1, sun);
        break;
      case 1:
        blob(.0, .0, shortest * .5, shortest * .4, -.05, rose);
        blob(1.0, .9, shortest * .5, shortest * .42, .07, aqua);
        blob(1.0, .35, shortest * .2, shortest * .28, 0, sun);
        break;
      case 2:
        blob(1.0, .12, shortest * .45, shortest * .5, .1, sun);
        blob(.0, .85, shortest * .5, shortest * .36, .05, aqua);
        blob(.9, 1.0, shortest * .3, shortest * .24, 0, rose);
        break;
      default:
        blob(.0, .15, shortest * .42, shortest * .5, .03, aqua);
        blob(1.0, .8, shortest * .5, shortest * .38, -.08, rose);
        blob(.5, 1.05, shortest * .4, shortest * .2, 0, sun);
    }

    // 2. Dot grid in one corner.
    final dot = Paint()..color = AppColors.plum.withAlpha(22);
    final gridLeft = (variant.isEven ? .68 : .06) * w;
    final gridTop = (variant < 2 ? .13 : .62) * h;
    for (var r = 0; r < 4; r++) {
      for (var c = 0; c < 6; c++) {
        canvas.drawCircle(Offset(gridLeft + c * 15, gridTop + r * 15), 1.4, dot);
      }
    }

    // 3. Two long, gentle curves.
    final curve = Paint()
      ..color = AppColors.olive.withAlpha(22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    final p1 = Path()
      ..moveTo(0, h * (.24 + variant * .02))
      ..cubicTo(w * .3, h * .18, w * .55, h * .34, w, h * .26);
    final p2 = Path()
      ..moveTo(0, h * (.78 - variant * .02))
      ..cubicTo(w * .35, h * .86, w * .65, h * .7, w, h * .8);
    canvas.drawPath(p1, curve);
    canvas.drawPath(p2, curve);

    // 4. Tiny medical glyphs.
    for (final s in _spots) {
      canvas.save();
      canvas.translate(s.x * w, s.y * h);
      canvas.rotate(s.turns * math.pi * 2);
      _drawGlyph(canvas, s);
      canvas.restore();
    }
  }

  void _drawGlyph(Canvas canvas, _Spot s) {
    final fill = Paint()..color = s.color;
    final line = Paint()
      ..color = s.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    final u = s.size;
    switch (s.glyph) {
      case _Glyph.capsule:
        final r = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: u * 1.6, height: u * .62), Radius.circular(u * .31));
        canvas.drawRRect(r, line..strokeWidth = 1.8);
        canvas.save();
        canvas.clipRRect(r);
        canvas.drawRect(Rect.fromLTWH(0, -u, u * 1.6, u * 2), fill);
        canvas.restore();
        break;
      case _Glyph.pill:
        canvas.drawCircle(Offset.zero, u * .38, fill);
        canvas.drawLine(Offset(-u * .38, 0), Offset(u * .38, 0), Paint()..color = AppColors.canvas.withAlpha(150)..strokeWidth = 1.6);
        break;
      case _Glyph.cross:
        canvas.drawLine(Offset(0, -u * .45), Offset(0, u * .45), line..strokeWidth = u * .22);
        canvas.drawLine(Offset(-u * .45, 0), Offset(u * .45, 0), line);
        break;
      case _Glyph.drop:
        final d = Path()
          ..moveTo(0, -u * .5)
          ..cubicTo(u * .5, u * .05, u * .4, u * .5, 0, u * .5)
          ..cubicTo(-u * .4, u * .5, -u * .5, u * .05, 0, -u * .5)
          ..close();
        canvas.drawPath(d, fill);
        break;
      case _Glyph.ring:
        canvas.drawCircle(Offset.zero, u * .4, line..strokeWidth = 2.4);
        break;
    }
  }

  @override
  bool shouldRepaint(_PatternPainter old) => old.variant != variant;
}
