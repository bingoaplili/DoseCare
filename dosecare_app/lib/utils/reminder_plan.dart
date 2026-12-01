import '../models/records_models.dart';
import 'date_labels.dart';

/// One local notification to schedule for an appointment.
class PlannedReminder {
  final int id;
  final int appointmentId;
  final DateTime at; // device-local wall-clock time
  final String title;
  final String body;

  const PlannedReminder({
    required this.id,
    required this.appointmentId,
    required this.at,
    required this.title,
    required this.body,
  });
}

const int dayBeforeHour = 9; // "the day before" reminder: 9:00 AM
const int onDayHour = 8; // "on the day" reminder: 8:00 AM (or 1 hour before an early appointment)

/// Notification ids are `appointmentId * 10 + slot`, so they are stable and
/// can be cancelled again without storing anything.
int reminderId(int appointmentId, int slot) => appointmentId * 10 + slot;

/// Which reminders an appointment needs, from "now" onward.
/// Only scheduled appointments get reminders; completed or cancelled ones get none.
List<PlannedReminder> planReminders(AppointmentRecord a, DateTime now) {
  if (a.status != 'scheduled') return const [];

  final who = a.doctorName == null || a.doctorName!.isEmpty ? 'your doctor' : a.doctorName!;
  final d = a.visitDate;
  final time = a.visitTime;
  final timeText = time == null ? '' : ' at ${DateLabels.clock12(time.hour, time.minute)}';
  final where = [if (a.clinic != null && a.clinic!.isNotEmpty) a.clinic!, if (a.location != null && a.location!.isNotEmpty) a.location!].join(', ');
  final tail = [if (a.reason != null && a.reason!.isNotEmpty) a.reason!, if (where.isNotEmpty) where].join(' • ');
  String body(String when) => '$when with $who$timeText${tail.isEmpty ? '' : '. $tail'}';

  final out = <PlannedReminder>[];

  if (a.remindDayBefore) {
    out.add(PlannedReminder(
      id: reminderId(a.id, 1),
      appointmentId: a.id,
      at: DateTime(d.year, d.month, d.day - 1, dayBeforeHour),
      title: 'Appointment tomorrow',
      body: body('Tomorrow: appointment'),
    ));
  }

  if (a.remindOnDay) {
    var at = DateTime(d.year, d.month, d.day, onDayHour);
    if (time != null) {
      final visit = DateTime(d.year, d.month, d.day, time.hour, time.minute);
      if (!visit.isAfter(at.add(const Duration(hours: 1)))) {
        at = visit.subtract(const Duration(hours: 1)); // early appointment: remind an hour before
        if (at.day != d.day) at = DateTime(d.year, d.month, d.day, 0, 5);
      }
    }
    out.add(PlannedReminder(
      id: reminderId(a.id, 2),
      appointmentId: a.id,
      at: at,
      title: 'Appointment today',
      body: body('Today: appointment'),
    ));
  }

  final custom = a.customReminderAt;
  if (custom != null) {
    out.add(PlannedReminder(
      id: reminderId(a.id, 3),
      appointmentId: a.id,
      at: custom,
      title: 'Appointment reminder',
      body: body('Reminder: appointment on ${DateLabels.shortDate(d)}'),
    ));
  }

  return [for (final r in out) if (r.at.isAfter(now)) r];
}
