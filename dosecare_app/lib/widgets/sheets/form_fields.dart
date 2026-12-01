import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_labels.dart';
import 'sheet_widgets.dart';

/// Tap-to-pick date field that matches [sheetFieldDecoration].
class DateInputField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final DateTime? firstDate;
  final DateTime? lastDate;

  /// Show a clear button (for optional dates such as filters).
  final bool clearable;

  const DateInputField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.firstDate,
    this.lastDate,
    this.clearable = false,
  });

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final first = firstDate ?? DateTime(now.year - 30);
    final last = lastDate ?? DateTime(now.year + 1, 12, 31);
    var initial = value ?? now;
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (picked != null) onChanged(DateTime(picked.year, picked.month, picked.day));
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _pick(context),
      child: InputDecorator(
        isEmpty: value == null,
        decoration: sheetFieldDecoration(label).copyWith(
          suffixIcon: clearable && value != null
              ? IconButton(
                  tooltip: 'Clear',
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => onChanged(null),
                )
              : const Icon(Icons.event_rounded, color: AppColors.mutedText),
        ),
        child: Text(
          value == null ? '' : DateLabels.shortDate(value!),
          style: AppTextStyles.interText(size: 15, color: AppColors.inkPlum),
        ),
      ),
    );
  }
}

/// Tap-to-pick time field that matches [sheetFieldDecoration].
class TimeInputField extends StatelessWidget {
  final String label;
  final TimeOfDay? value;
  final ValueChanged<TimeOfDay?> onChanged;
  final bool clearable;

  const TimeInputField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.clearable = true,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () async {
        final picked = await showTimePicker(context: context, initialTime: value ?? const TimeOfDay(hour: 9, minute: 0));
        if (picked != null) onChanged(picked);
      },
      child: InputDecorator(
        isEmpty: value == null,
        decoration: sheetFieldDecoration(label).copyWith(
          suffixIcon: clearable && value != null
              ? IconButton(
                  tooltip: 'Clear',
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => onChanged(null),
                )
              : const Icon(Icons.schedule_rounded, color: AppColors.mutedText),
        ),
        child: Text(
          value == null ? '' : DateLabels.clock12(value!.hour, value!.minute),
          style: AppTextStyles.interText(size: 15, color: AppColors.inkPlum),
        ),
      ),
    );
  }
}

/// Required-text validator with a friendly message and a max length.
String? requiredText(String? value, String message, {int max = 120}) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return message;
  if (text.length > max) return 'Please keep this under $max characters.';
  return null;
}

/// Optional-text validator (only checks the max length).
String? optionalText(String? value, {int max = 255}) {
  if ((value?.trim().length ?? 0) > max) return 'Please keep this under $max characters.';
  return null;
}

/// Minimal email check; empty is fine because email is optional.
String? optionalEmail(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return null;
  if (!RegExp(r'^[\w\.\-+]+@[\w\-]+\.[a-zA-Z]{2,}$').hasMatch(text)) return 'Please enter a valid email address.';
  return null;
}

/// Small grey label above a group of chips.
class ChipGroupLabel extends StatelessWidget {
  final String text;
  const ChipGroupLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: AppTextStyles.jakarta(size: 13, color: AppColors.mutedText)),
      );
}
