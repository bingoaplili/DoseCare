import 'package:flutter/material.dart';
import 'app_background.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Page layout for screens opened from the Health Hub (not bottom tabs):
/// cream canvas, app bar with back button, centred scrolling column.
class SubPage extends StatelessWidget {
  final String title;
  final List<Widget> actions;
  final List<Widget> children;
  final Widget? floatingActionButton;
  final Future<void> Function()? onRefresh;

  const SubPage({
    super.key,
    required this.title,
    required this.children,
    this.actions = const [],
    this.floatingActionButton,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    Widget list = ListView(
      physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
      children: children,
    );
    if (onRefresh != null) {
      list = RefreshIndicator(color: AppColors.plum, onRefresh: onRefresh!, child: list);
    }
    return AppScaffold(variant: 0,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(title, style: AppTextStyles.sectionHeading),
        actions: actions,
      ),
      floatingActionButton: floatingActionButton,
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: list),
      ),
    );
  }
}

/// Round plum "+" floating button (same look as [HeaderAddButton]).
class PlumFab extends StatelessWidget {
  final VoidCallback onPressed;
  final String tooltip;
  final IconData icon;

  const PlumFab({super.key, required this.onPressed, required this.tooltip, this.icon = Icons.add_rounded});

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      onPressed: onPressed,
      tooltip: tooltip,
      backgroundColor: AppColors.plum,
      foregroundColor: AppColors.popcorn,
      elevation: 2,
      shape: const CircleBorder(),
      child: Icon(icon, size: 28),
    );
  }
}
