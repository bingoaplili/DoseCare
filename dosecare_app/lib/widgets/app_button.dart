import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Primary DoseCare action button: Chocolate Plum pill.
/// States: normal, pressed (darker + slight shrink), loading (spinner, stays
/// plum), disabled (muted). Existing parameters are unchanged; [trailingIcon]
/// is optional.
class AppButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? trailingIcon;

  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.trailingIcon,
  });

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.isLoading;

  void _setPressed(bool v) {
    if (_pressed != v && mounted) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final loading = widget.isLoading;
    // A raw pointer Listener reports presses even though the inner button
    // wins the gesture, so the scale/darken feedback is always shown.
    return Listener(
      onPointerDown: (_) => _enabled ? _setPressed(true) : null,
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.985 : 1,
        duration: const Duration(milliseconds: 90),
        child: ElevatedButton(
          onPressed: _enabled ? widget.onPressed : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: _pressed ? AppColors.plumDeep : AppColors.plum,
            foregroundColor: AppColors.card,
            disabledBackgroundColor:
                loading ? AppColors.plum : AppColors.disabledFill,
            disabledForegroundColor:
                loading ? AppColors.card : AppColors.disabledText,
            overlayColor: AppColors.popcorn,
            minimumSize: const Size.fromHeight(56),
            shape: const StadiumBorder(),
            elevation: 0,
            shadowColor: Colors.transparent,
            textStyle: AppTextStyles.jakarta(
                size: 15.5, weight: FontWeight.w700, letterSpacing: 0.2),
          ),
          child: loading
              ? const SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    valueColor:
                        AlwaysStoppedAnimation<Color>(AppColors.popcorn),
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(widget.label),
                    if (widget.trailingIcon != null) ...[
                      const SizedBox(width: 8),
                      Icon(widget.trailingIcon, size: 20),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

/// Secondary (outlined) button, used for lower-emphasis actions.
class AppSecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const AppSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      child: Text(label),
    );
  }
}
