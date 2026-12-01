import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Shared page layout for the Medicines, Timeline, Rx Docs and Adherence tabs:
/// header (title, subtitle, optional trailing action) + one scrolling list.
///
/// `primary: false` matters: all tabs live inside one IndexedStack, so their
/// lists must not share the route's PrimaryScrollController.
class TabPage extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? trailing;
  final Widget? leading;
  final List<Widget> children;

  const TabPage({
    super.key,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.leading,
    required this.children,
  });

  /// Space reserved so the last item can scroll clear of the floating nav.
  static const double bottomClearance = 112;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListView(
        primary: false,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, bottomClearance),
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 20, bottom: 18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 10)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: AppTextStyles.jakarta(
                              size: 28,
                              weight: FontWeight.w700,
                              color: AppColors.plum,
                              letterSpacing: -0.4)),
                      const SizedBox(height: 2),
                      Text(subtitle, style: AppTextStyles.interText(size: 14)),
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 12), trailing!],
              ],
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}

/// Round plum "+" button used in page headers.
class HeaderAddButton extends StatelessWidget {
  final VoidCallback onTap;
  final String tooltip;
  const HeaderAddButton(
      {super.key, required this.onTap, required this.tooltip});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.plum,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: const SizedBox(
            width: 48,
            height: 48,
            child: Icon(Icons.add_rounded, color: AppColors.popcorn, size: 26),
          ),
        ),
      ),
    );
  }
}
