import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../utils/date_labels.dart';
import 'dose_service.dart';

/// Everything a medicine notification needs when it is tapped or one of its
/// buttons (Taken / Snooze / Skip) is pressed, even when the app is closed.

const String dosePayloadPrefix = 'dose:';
const String doseChannelId = 'doses';
const String doseAlarmChannelId = 'doses_alarm'; // loud channel for the at-the-time alert
const String doseCategoryId = 'dose_actions';
const int snoozeMinutes = 10;

const String actionTaken = 'taken';
const String actionSnooze = 'snooze';
const String actionSkip = 'skip';

/// Set when the user taps a medicine notification; AppShell opens that prescription.
final ValueNotifier<int?> openPrescriptionRequest = ValueNotifier<int?>(null);

/// Set when the alarm should be shown on screen (the dose time arrived while the app is open,
/// or the user tapped the at-the-time notification). AppShell opens the alarm screen.
class AlarmRequest {
  final DosePayload payload;
  final bool playSound; // false when the user taps an old notification: show the buttons, stay quiet
  const AlarmRequest(this.payload, {required this.playSound});
}

final ValueNotifier<AlarmRequest?> openAlarmRequest = ValueNotifier<AlarmRequest?>(null);

/// "9 PM" / "9:30 PM", for the spoken reminder.
String spokenTime(DateTime t) {
  final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final period = t.hour >= 12 ? 'PM' : 'AM';
  return t.minute == 0 ? '$hour $period' : '$hour:${t.minute.toString().padLeft(2, '0')} $period';
}

class DosePayload {
  final int medicineId;
  final String slot;
  final DateTime doseDate;
  final String kind; // advance | main | snooze
  final String label; // the ACTIVE medicine, e.g. "Ace 500 mg"
  final String? strength;
  final String foodInstruction;
  final int? prescriptionId;
  final String? timeLabel; // e.g. "9 PM", spoken by the alarm
  final int? fireAtMs; // when the notification was due (milliseconds since 1970)

  const DosePayload({
    required this.medicineId,
    required this.slot,
    required this.doseDate,
    required this.kind,
    required this.label,
    this.strength,
    this.foodInstruction = 'any',
    this.prescriptionId,
    this.timeLabel,
    this.fireAtMs,
  });

  String encode({String? kindOverride, int? fireAtMs}) => dosePayloadPrefix +
      jsonEncode({
        'm': medicineId,
        's': slot,
        'd': DateLabels.apiDate(doseDate),
        'k': kindOverride ?? kind,
        'n': label,
        if (strength != null) 'x': strength,
        'i': foodInstruction,
        if (prescriptionId != null) 'p': prescriptionId,
        if (timeLabel != null) 't': timeLabel,
        if ((fireAtMs ?? this.fireAtMs) != null) 'f': fireAtMs ?? this.fireAtMs,
      });

  static DosePayload? decode(String? raw) {
    if (raw == null || !raw.startsWith(dosePayloadPrefix)) return null;
    try {
      final map = jsonDecode(raw.substring(dosePayloadPrefix.length)) as Map<String, dynamic>;
      return DosePayload(
        medicineId: map['m'] as int,
        slot: map['s'] as String,
        doseDate: DateTime.parse(map['d'] as String),
        kind: map['k'] as String,
        label: map['n'] as String,
        strength: map['x'] as String?,
        foodInstruction: map['i'] as String? ?? 'any',
        prescriptionId: map['p'] as int?,
        timeLabel: map['t'] as String?,
        fireAtMs: map['f'] as int?,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Buttons are only shown on the at-the-time notification (and on a snooze), never on the
/// one-hour warning. Nothing is marked as taken until the user presses "Taken".
NotificationDetails doseDetails({required bool withActions}) => NotificationDetails(
      android: AndroidNotificationDetails(
        withActions ? doseAlarmChannelId : doseChannelId,
        withActions ? 'Medicine alarms' : 'Medicine reminders',
        channelDescription: withActions ? 'The alarm at the time you take your medicine' : 'The one-hour-before reminder',
        importance: Importance.max,
        priority: Priority.high,
        category: withActions ? AndroidNotificationCategory.alarm : AndroidNotificationCategory.reminder,
        // The at-the-time alert plays a loud alarm sound and keeps repeating until it is dismissed or
        // one of its buttons is pressed (Android's "insistent" flag = 4).
        sound: withActions ? const RawResourceAndroidNotificationSound('dose_alarm') : null,
        audioAttributesUsage: withActions ? AudioAttributesUsage.alarm : AudioAttributesUsage.notification,
        additionalFlags: withActions ? Int32List.fromList(<int>[4]) : null,
        ongoing: withActions,
        autoCancel: true,
        color: const Color(0xFF352331),
        actions: withActions
            ? const [
                AndroidNotificationAction(actionTaken, 'Taken', cancelNotification: true),
                AndroidNotificationAction(actionSnooze, 'Snooze 10 min', cancelNotification: true),
                AndroidNotificationAction(actionSkip, 'Skip', cancelNotification: true),
              ]
            : null,
      ),
      iOS: DarwinNotificationDetails(
        sound: 'dose_alarm.wav',
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        categoryIdentifier: withActions ? doseCategoryId : null,
      ),
    );

final List<DarwinNotificationCategory> doseNotificationCategories = [
  DarwinNotificationCategory(
    doseCategoryId,
    actions: [
      DarwinNotificationAction.plain(actionTaken, 'Taken'),
      DarwinNotificationAction.plain(actionSnooze, 'Snooze 10 min'),
      DarwinNotificationAction.plain(actionSkip, 'Skip'),
    ],
  ),
];

/// Foreground callback (tap, or a button while the app is alive).
Future<void> handleDoseResponse(NotificationResponse response) async {
  final payload = DosePayload.decode(response.payload);
  if (payload == null) return; // not a medicine notification (e.g. an appointment)
  switch (response.actionId) {
    case actionTaken:
      await recordDoseAction(payload, 'taken');
      break;
    case actionSkip:
      await recordDoseAction(payload, 'skipped');
      break;
    case actionSnooze:
      await scheduleSnooze(payload, response.id);
      break;
    default: // the notification body was tapped
      if (payload.kind == 'advance') {
        openPrescriptionRequest.value = payload.prescriptionId;
      } else {
        openAlarmRequest.value = AlarmRequest(payload, playSound: false);
      }
  }
}

/// Background callback: runs in its own isolate while the app is closed.
@pragma('vm:entry-point')
Future<void> doseNotificationBackground(NotificationResponse response) => handleDoseResponse(response);

/// Records Taken / Skipped through the backend. Returns false when it could not be saved
/// (for example offline), so the screen can say so instead of pretending it worked.
Future<bool> recordDoseAction(DosePayload p, String status) async {
  try {
    await DoseService().log(
      medicineId: p.medicineId,
      slot: p.slot,
      day: DateTime.now(),
      doseDay: p.doseDate,
      status: status,
    );
    if (status == 'taken' || status == 'skipped') {
      await cancelDoseReminders(
        medicineId: p.medicineId,
        slot: p.slot,
        doseDate: p.doseDate,
      );
    }
    return true;
  } catch (e) {
    // Offline or logged out: nothing is recorded, and the dose stays pending in the app.
    if (kDebugMode) debugPrint('[doses] could not record $status: $e');
    return false;
  }
}

Future<void> cancelDoseReminders({
  required int medicineId,
  required String slot,
  required DateTime doseDate,
}) async {
  final plugin = FlutterLocalNotificationsPlugin();
  for (final pending in await plugin.pendingNotificationRequests()) {
    final payload = DosePayload.decode(pending.payload);
    if (payload == null) continue;
    if (payload.medicineId == medicineId &&
        payload.slot == slot &&
        payload.doseDate.year == doseDate.year &&
        payload.doseDate.month == doseDate.month &&
        payload.doseDate.day == doseDate.day) {
      await plugin.cancel(pending.id);
    }
  }
}

Future<void> scheduleSnooze(DosePayload p, int? originalId) async {
  try {
    tzdata.initializeTimeZones();
    final at = DateTime.now().add(const Duration(minutes: snoozeMinutes));
    await FlutterLocalNotificationsPlugin().zonedSchedule(
      ((originalId ?? (p.medicineId * 7919 + p.slot.codeUnits.fold<int>(0, (a, b) => a * 31 + b))) ^ 0x35A5A5A5) & 0x7FFFFFFF,
      'Time to take your ${p.label}',
      'Reminder snoozed. Time to take your ${p.label}.',
      tz.TZDateTime.from(at, tz.UTC),
      doseDetails(withActions: true),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: p.encode(kindOverride: 'snooze', fireAtMs: at.millisecondsSinceEpoch),
    );
  } catch (e) {
    if (kDebugMode) debugPrint('[doses] could not snooze: $e');
  }
}
