import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/records_models.dart';
import '../utils/reminder_plan.dart';
import 'api_service.dart';
import 'dose_notification_actions.dart';
import 'records_service.dart';

/// Local (on-device) appointment reminders for iOS and Android.
///
/// The appointments themselves live on the backend; this service only turns
/// them into scheduled notifications. [syncFromServer] rebuilds every
/// appointment notification from the saved data, so a reinstall, a new phone or
/// an edit on another device never leaves stale or missing reminders.
class ReminderService {
  ReminderService._();
  static final ReminderService instance = ReminderService._();

  static const String _payloadPrefix = 'appointment:';

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    final settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      // Permission is requested later, when the user first sets a reminder.
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
        // Taken / Snooze / Skip buttons for medicine notifications.
        notificationCategories: doseNotificationCategories,
      ),
    );
    // One plugin, one set of callbacks: medicine notifications are recognised by their payload.
    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: handleDoseResponse,
      onDidReceiveBackgroundNotificationResponse: doseNotificationBackground,
    );
    _ready = true;
  }

  /// Asks the user for notification permission. Returns true if granted.
  Future<bool> requestPermission() async {
    await init();
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      return await ios.requestPermissions(alert: true, badge: true, sound: true) ?? false;
    }
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) return await android.requestNotificationsPermission() ?? false;
    return false;
  }

  Future<bool> permissionGranted() async {
    await init();
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      final p = await ios.checkPermissions();
      return p?.isEnabled ?? false;
    }
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return await android?.areNotificationsEnabled() ?? false;
  }

  /// Replaces all appointment notifications with the plan for [appointments].
  /// Returns how many reminders were scheduled.
  Future<int> sync(List<AppointmentRecord> appointments, {DateTime? now}) async {
    await init();
    final current = now ?? DateTime.now();

    // 1. Remove what we scheduled before (including reminders of deleted appointments).
    final pending = await _plugin.pendingNotificationRequests();
    for (final request in pending) {
      if ((request.payload ?? '').startsWith(_payloadPrefix)) await _plugin.cancel(request.id);
    }

    // 2. Schedule what is still ahead.
    var count = 0;
    for (final appointment in appointments) {
      for (final reminder in planReminders(appointment, current)) {
        try {
          await _plugin.zonedSchedule(
            reminder.id,
            reminder.title,
            reminder.body,
            // The same instant, expressed in UTC: correct on every device time zone.
            tz.TZDateTime.from(reminder.at, tz.UTC),
            const NotificationDetails(
              android: AndroidNotificationDetails(
                'appointments',
                'Appointment reminders',
                channelDescription: 'Reminders for doctor appointments and follow-ups',
                importance: Importance.high,
                priority: Priority.high,
                color: Color(0xFF352331),
              ),
              iOS: DarwinNotificationDetails(presentAlert: true, presentBadge: true, presentSound: true),
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: '$_payloadPrefix${reminder.appointmentId}',
          );
          count++;
        } catch (e) {
          if (kDebugMode) debugPrint('[reminders] could not schedule ${reminder.id}: $e');
        }
      }
    }
    return count;
  }

  /// Loads every appointment from the backend and rebuilds the reminders.
  /// Safe to call often; failures (e.g. offline) are ignored.
  Future<void> syncFromServer(RecordsService service) async {
    try {
      final all = await service.appointments(scope: 'upcoming', today: DateTime.now());
      await sync(all);
    } on ApiException {
      // Keep the reminders that are already scheduled.
    } catch (e) {
      if (kDebugMode) debugPrint('[reminders] sync failed: $e');
    }
  }
}
