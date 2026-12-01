import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Rounded search box in the DoseCare style, with a clear button.
class AppSearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  const AppSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        cursorColor: AppColors.plum,
        style: AppTextStyles.interText(size: 15, color: AppColors.inkPlum),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: AppTextStyles.interText(size: 15, color: AppColors.disabledText),
          filled: true,
          fillColor: AppColors.card,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          prefixIcon: const Icon(Icons.search_rounded, color: AppColors.mutedText),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear',
                  icon: const Icon(Icons.close_rounded, size: 20, color: AppColors.mutedText),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
          border: _border(AppColors.hairline),
          enabledBorder: _border(AppColors.hairline),
          focusedBorder: _border(AppColors.plum, 1.5),
        ),
      ),
    );
  }

  OutlineInputBorder _border(Color color, [double width = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: BorderSide(color: color, width: width),
      );
}
