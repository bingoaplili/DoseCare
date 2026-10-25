import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

/// Shared page frame for Login and Register: warm canvas, keyboard-safe
/// scrolling, and a footer pinned to the bottom on tall screens (but pushed
/// down naturally on short screens or when the keyboard is open).
class AuthLayout extends StatelessWidget {
  final Widget content;
  final Widget footer;

  /// Use [SystemUiOverlayStyle.light] when the top of the page is dark.
  final SystemUiOverlayStyle statusBarStyle;

  const AuthLayout({
    super.key,
    required this.content,
    required this.footer,
    this.statusBarStyle = SystemUiOverlayStyle.dark,
  });

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: statusBarStyle.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        body: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                children: [
                  content,
                  const Spacer(),
                  SafeArea(top: false, child: footer),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// DoseCare mark + wordmark, same icon as the dashboard top bar.
class AuthBrand extends StatelessWidget {
  final bool onDark;
  const AuthBrand({super.key, this.onDark = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: onDark ? AppColors.popcorn : AppColors.plum,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(Icons.medication_rounded,
              color: onDark ? AppColors.plum : AppColors.popcorn, size: 22),
        ),
        const SizedBox(width: 10),
        Text(
          'DoseCare',
          style: AppTextStyles.jakarta(
            size: 19,
            weight: FontWeight.w800,
            color: onDark ? AppColors.card : AppColors.plum,
            letterSpacing: -0.2,
          ),
        ),
      ],
    );
  }
}

/// Inline, friendly error shown above the submit button.
class AuthErrorBanner extends StatelessWidget {
  final String? message;
  const AuthErrorBanner({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: message == null
          ? const SizedBox(width: double.infinity)
          : Semantics(
              liveRegion: true,
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 16),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0x14B84C3E),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0x40B84C3E)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(Icons.error_outline_rounded,
                          size: 19, color: AppColors.error),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(message!,
                          style: AppTextStyles.interText(
                                  size: 13.5,
                                  color: AppColors.error,
                                  height: 1.4)
                              .copyWith(fontWeight: FontWeight.w500)),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

/// "Don't have an account? Create one": quiet text link under the form.
class AuthFooterLink extends StatelessWidget {
  final String prompt;
  final String action;
  final VoidCallback? onTap;

  const AuthFooterLink(
      {super.key,
      required this.prompt,
      required this.action,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.plum,
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 16),
          ),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                    text: '$prompt ',
                    style: AppTextStyles.interText(
                        size: 14.5, color: AppColors.mutedText)),
                TextSpan(
                  text: action,
                  style: AppTextStyles.jakarta(
                          size: 14.5,
                          weight: FontWeight.w700,
                          color: AppColors.plum)
                      .copyWith(
                          decoration: TextDecoration.underline,
                          decorationColor: AppColors.plum),
                ),
              ],
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
