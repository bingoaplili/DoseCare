import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// One snackbar helper so success/error messages look the same everywhere.
void showToast(BuildContext context, String text, {bool error = false}) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), backgroundColor: error ? AppColors.error : null));
}
