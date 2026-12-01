/// State of one scheduled dose on the dashboard.
enum DoseStatus { taken, upcoming, pending, skipped, missed }

/// One dose in today's schedule (or the "next dose" card).
class ScheduledDose {
  final String medicineName;
  final String instruction; // e.g. "1 tablet · After lunch"
  final String timeLabel; // e.g. "2:00 PM"
  final DoseStatus status;

  /// Set when the dose comes from the backend schedule, so it can be marked
  /// as taken (which lowers the stock) or un-marked.
  final int? medicineId;
  final String? slot; // "morning" | "afternoon" | "night"
  final int? doseLogId;

  /// Week 11: shown under the reminder, e.g. "Generic: Paracetamol • Prescribed as Napa 500 mg".
  final String? brandNote;

  const ScheduledDose({
    required this.medicineName,
    required this.instruction,
    required this.timeLabel,
    required this.status,
    this.medicineId,
    this.slot,
    this.doseLogId,
    this.brandNote,
  });
}

/// One line in the recent-activity feed.
class ActivityItem {
  final String title;
  final String timeLabel;

  const ActivityItem({required this.title, required this.timeLabel});
}

/// Everything the Today dashboard needs to draw itself.
/// A brand-new account has no data, so [empty] is a valid, fully
/// supported state (the dashboard shows polished empty states for it).
class DashboardSummary {
  final ScheduledDose? nextDose;
  final List<ScheduledDose> todaysDoses;
  final int activeMedicineCount;
  final int lowStockCount;
  final List<ActivityItem> recentActivity;

  const DashboardSummary({
    this.nextDose,
    this.todaysDoses = const [],
    this.activeMedicineCount = 0,
    this.lowStockCount = 0,
    this.recentActivity = const [],
  });

  static const DashboardSummary empty = DashboardSummary();

  int get totalDoses => todaysDoses.length;

  int get takenDoses =>
      todaysDoses.where((d) => d.status == DoseStatus.taken).length;

  /// 0.0 – 1.0. Zero when nothing is scheduled.
  double get completion => totalDoses == 0 ? 0 : takenDoses / totalDoses;
}
