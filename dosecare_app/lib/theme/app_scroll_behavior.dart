import 'package:flutter/material.dart';

/// App-wide scrolling: firm, predictable, no stretch or bounce at the ends.
/// Material's default is the Android 12 "stretch" overscroll effect (and
/// bouncing on iOS), which is what made the Dashboard feel rubbery.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const ClampingScrollPhysics();

  @override
  Widget buildOverscrollIndicator(
          BuildContext context, Widget child, ScrollableDetails details) =>
      child;
}
