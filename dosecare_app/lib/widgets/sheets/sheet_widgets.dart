import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

const Color _fieldFill = Color(0xFFF8F1E6);

Future<T?> showDoseCareSheet<T>(BuildContext context, WidgetBuilder builder) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.card,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
    builder: builder,
  );
}

/// Title, subtitle and drag handle; lifts above the keyboard.
class SheetScaffold extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;
  const SheetScaffold(
      {super.key,
      required this.title,
      required this.subtitle,
      required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: AppColors.hairline,
                    borderRadius: BorderRadius.circular(99)),
              ),
            ),
            const SizedBox(height: 18),
            Text(title,
                style: AppTextStyles.jakarta(
                    size: 22, weight: FontWeight.w700, color: AppColors.plum)),
            const SizedBox(height: 4),
            Text(subtitle, style: AppTextStyles.interText(size: 14)),
            const SizedBox(height: 18),
            child,
          ],
        ),
      ),
    );
  }
}

InputDecoration sheetFieldDecoration(String label, {String? hint}) {
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: c, width: w),
      );
  return InputDecoration(
    labelText: label,
    hintText: hint,
    filled: true,
    fillColor: _fieldFill,
    labelStyle: AppTextStyles.jakarta(
        size: 14, weight: FontWeight.w500, color: AppColors.mutedText),
    floatingLabelStyle: AppTextStyles.jakarta(size: 13, color: AppColors.plum),
    hintStyle: AppTextStyles.interText(size: 14, color: AppColors.disabledText),
    border: border(AppColors.hairline),
    enabledBorder: border(AppColors.hairline),
    focusedBorder: border(AppColors.plum, 1.5),
    errorBorder: border(AppColors.error, 1.5),
    focusedErrorBorder: border(AppColors.error, 1.5),
  );
}

class SheetPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  const SheetPrimaryButton(
      {super.key, required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.plum,
        foregroundColor: AppColors.card,
        minimumSize: const Size.fromHeight(52),
        shape: const StadiumBorder(),
        elevation: 0,
        textStyle: AppTextStyles.jakarta(size: 15),
      ),
      child: Text(label),
    );
  }
}

/// Honest storage note shown at the bottom of entry sheets.
class SheetNote extends StatelessWidget {
  final String text;
  const SheetNote({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(Icons.info_outline_rounded,
              size: 16, color: AppColors.mutedText),
        ),
        const SizedBox(width: 8),
        Expanded(
            child: Text(text,
                style: AppTextStyles.interText(size: 12.5, height: 1.4))),
      ],
    );
  }
}
