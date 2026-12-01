import 'package:flutter/material.dart';

import '../services/records_service.dart';
import '../services/reminder_service.dart';
import 'toast.dart';

/// Call after any appointment is created, edited, completed, cancelled or deleted.
/// Asks for notification permission the first time reminders are wanted (iOS
/// shows its own prompt), then rebuilds the scheduled reminders from the backend.
Future<void> afterAppointmentChange(
  BuildContext context,
  RecordsService service, {
  bool wantsReminders = false,
}) async {
  final reminders = ReminderService.instance;
  if (wantsReminders) {
    var granted = await reminders.permissionGranted();
    if (!granted) granted = await reminders.requestPermission();
    if (!granted && context.mounted) {
      showToast(
        context,
        'Notifications are turned off for DoseCare, so reminders cannot appear. You can enable them in your phone settings.',
        error: true,
      );
    }
  }
  await reminders.syncFromServer(service);
}
