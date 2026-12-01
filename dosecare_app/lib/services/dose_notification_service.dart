import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import '../models/dose_notification_models.dart';
import 'api_service.dart';
import 'dose_notification_actions.dart';
import 'reminder_service.dart';

/// Schedules the phone's local medicine notifications from the backend plan
/// (GET /reminders/plan). The plan is the single source of truth: it contains the
/// one-hour-before and at-the-time notifications, already worded with the ACTIVE
/// medicine name, and a stable id for each, so syncing again replaces rather than
/// duplicates them.
class DoseNotificationService {
  DoseNotificationService._();
  static final DoseNotificationService instance = DoseNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  Timer? _alarmTimer;
  bool _launchHandled = false;

  DosePayload _payloadFor(PlannedNotification n) => DosePayload(
        medicineId: n.medicineId,
        slot: n.slot,
        doseDate: n.doseDate,
        kind: n.kind,
        label: n.activeName,
        strength: n.activeStrength,
        foodInstruction: n.foodInstruction,
        prescriptionId: n.prescriptionId,
        timeLabel: spokenTime(n.fireAt),
        fireAtMs: n.fireAt.millisecondsSinceEpoch,
      );

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  Future<void> init() async {
    await ReminderService.instance.init(); // creates the plugin with the shared callbacks
    if (_launchHandled) return;
    _launchHandled = true;

    final launch = await _plugin.getNotificationAppLaunchDetails();
    final response = launch?.notificationResponse;

    if (launch?.didNotificationLaunchApp == true && response != null) {
      await handleDoseResponse(response);
    }
  }

  Future<bool> requestPermission() => ReminderService.instance.requestPermission();
  Future<bool> permissionGranted() => ReminderService.instance.permissionGranted();

  /// Android 12+: exact alarms need the user's permission. Without it we still schedule,
  /// but the system may delay a notification by a few minutes to save battery.
  Future<bool> canScheduleExact() async => await _android?.canScheduleExactNotifications() ?? true;
  Future<void> requestExactAlarms() async => _android?.requestExactAlarmsPermission();

  /// Fetches the plan, or throws [ApiException] (e.g. offline).
  Future<List<PlannedNotification>> fetchPlan({DateTime? now}) async {
    final current = now ?? DateTime.now();
    final local = DateTime(current.year, current.month, current.day, current.hour, current.minute, current.second);
    final response = await ApiService().send(
      'GET',
      '/reminders/plan',
      query: {'now': local.toIso8601String(), 'horizon_days': '7'},
    );
    final list = (response.body['notifications'] as List?) ?? const [];
    return list.map((e) => PlannedNotification.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Replaces every medicine notification with [plan]. Returns how many were scheduled.
  Future<int> schedule(List<PlannedNotification> plan, {DateTime? now}) async {
    await init();
    final current = now ?? DateTime.now();
    // 1. Remove what was scheduled before: deleted, paused, edited or re-branded medicines vanish here.
    for (final pending in await _plugin.pendingNotificationRequests()) {
      if ((pending.payload ?? '').startsWith(dosePayloadPrefix)) await _plugin.cancel(pending.id);
    }
    // 2. Schedule what is still ahead.
    final mode = await canScheduleExact() ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;
    var count = 0;
    for (final n in plan) {
      if (!n.fireAt.isAfter(current)) continue;
      final payload = _payloadFor(n);
      try {
        await _plugin.zonedSchedule(
          n.id,
          n.title,
          n.body,
          tz.TZDateTime.from(n.fireAt, tz.UTC), // the same instant, correct in every time zone
          doseDetails(withActions: !n.isAdvance),
          androidScheduleMode: mode,
          payload: payload.encode(),
        );
        count++;

        if (!n.isAdvance) {
          for (var repeat = 1; repeat <= 4; repeat++) {
            final repeatAt = n.fireAt.add(Duration(minutes: 15 * repeat));
            if (!repeatAt.isAfter(current)) continue;

            final repeatId =
                ((n.id ^ (0x35A5A5A5 + repeat * 7919)) & 0x7FFFFFFF);

            await _plugin.zonedSchedule(
              repeatId,
              'Time to take your ${payload.label}',
              'Reminder: take your ${payload.label}.',
              tz.TZDateTime.from(repeatAt, tz.UTC),
              doseDetails(withActions: true),
              androidScheduleMode: mode,
              payload: payload.encode(
                kindOverride: 'repeat',
                fireAtMs: repeatAt.millisecondsSinceEpoch,
              ),
            );
          }
        }
      } catch (e) {
        if (kDebugMode) debugPrint('[doses] could not schedule ${n.id}: $e');
      }
    }
    // Alarm screen opens only when the user taps the notification.
    return count;
  }

  /// Safe to call often. If the server cannot be reached the existing notifications are kept.
  Future<void> syncFromServer() async {
    try {
      if (!await permissionGranted()) return; // never prompts by itself; the Reminders screen does
      await schedule(await fetchPlan());
    } on ApiException {
      // keep what is already scheduled
    } catch (e) {
      if (kDebugMode) debugPrint('[doses] sync failed: $e');
    }
  }

  /// Called on logout so the next person on this phone does not receive these.
  Future<void> clearAll() async {
    _alarmTimer?.cancel();
    await init();
    for (final pending in await _plugin.pendingNotificationRequests()) {
      if ((pending.payload ?? '').startsWith(dosePayloadPrefix)) await _plugin.cancel(pending.id);
    }
  }
}
