import '../models/dashboard_summary.dart';
import '../models/medication_models.dart';
import '../models/stock_models.dart';
import 'date_labels.dart';

/// Turns the backend's "today" response into the [DashboardSummary] the
/// Today tab already knows how to draw.
///
/// A dose that is not taken is "upcoming" until its time passes, then
/// "pending". Doses the user logged as skipped or missed (Week 9) keep that status.
DashboardSummary summaryFromToday(DashboardToday today, DateTime now) {
  final nowMinutes = now.hour * 60 + now.minute;

  final doses = <ScheduledDose>[];
  for (final d in today.doses) {
    final parts = d.time.split(':');
    final minutes = (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0);

    final DoseStatus status;
    if (d.taken || d.status == 'taken') {
      status = DoseStatus.taken;
    } else if (d.status == 'skipped') {
      status = DoseStatus.skipped;
    } else if (d.status == 'missed') {
      status = DoseStatus.missed;
    } else if (minutes < nowMinutes) {
      status = DoseStatus.pending;
    } else {
      status = DoseStatus.upcoming;
    }

    final hasStrength = d.strength != null && d.strength!.isNotEmpty;
    final food = d.food == FoodInstruction.noPreference ? '' : ' · ${d.food.label}';
    doses.add(ScheduledDose(
      medicineName: hasStrength ? '${d.name} ${d.strength}' : d.name,
      instruction: '${d.unit.phrase(d.doseAmount)}$food',
      timeLabel: DateLabels.time12(d.time),
      status: status,
      medicineId: d.medicineId,
      slot: d.slot.api,
      doseLogId: d.doseLogId,
      brandNote: _brandNote(d),
    ));
  }

  ScheduledDose? next;
  for (final d in doses) {
    if (d.status == DoseStatus.upcoming) {
      next = d;
      break;
    }
  }
  if (next == null) {
    for (final d in doses) {
      if (d.status == DoseStatus.pending) {
        next = d;
        break;
      }
    }
  }

  return DashboardSummary(
    nextDose: next,
    todaysDoses: doses,
    activeMedicineCount: today.activeMedicineCount,
    lowStockCount: today.needsAttentionCount,
    recentActivity: [
      for (final a in today.recentActivity)
        ActivityItem(title: a.title, timeLabel: _activityLabel(a.at, now)),
    ],
  );
}

String _activityLabel(DateTime? at, DateTime now) {
  if (at == null) return '';
  final day = DateTime(at.year, at.month, at.day);
  final todayDate = DateTime(now.year, now.month, now.day);
  final diff = todayDate.difference(day).inDays;
  if (diff == 0) return DateLabels.clock12(at.hour, at.minute);
  if (diff == 1) return 'Yesterday';
  return DateLabels.shortDate(at);
}

/// "Generic: Paracetamol • Prescribed as Napa 500 mg" for a dose, or null.
String? _brandNote(DoseRecord d) {
  final parts = [
    if (d.genericName != null && d.genericName!.isNotEmpty) 'Generic: ${d.genericName}',
    if (d.brandChanged)
      'Prescribed as ${[d.prescribedName ?? d.name, if (d.prescribedStrength != null && d.prescribedStrength!.isNotEmpty) d.prescribedStrength!].join(' ')}',
  ];
  return parts.isEmpty ? null : parts.join(' • ');
}
