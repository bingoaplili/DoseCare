import '../utils/date_labels.dart';
import 'medication_models.dart';

/// Models for Weeks 9-10: dose history and the adherence dashboard.
/// Every figure is computed by the backend from the user's real dose logs.

enum DoseLogStatus {
  taken('taken', 'Taken'),
  skipped('skipped', 'Skipped'),
  missed('missed', 'Missed');

  final String api;
  final String label;
  const DoseLogStatus(this.api, this.label);

  static DoseLogStatus fromApi(String value) =>
      DoseLogStatus.values.firstWhere((s) => s.api == value, orElse: () => DoseLogStatus.missed);
}

class AdherenceCounts {
  final int scheduled;
  final int taken;
  final int skipped;
  final int missed;

  /// 0-100, or null when nothing has been scheduled (never an invented 0%).
  final double? percent;

  const AdherenceCounts({
    this.scheduled = 0,
    this.taken = 0,
    this.skipped = 0,
    this.missed = 0,
    this.percent,
  });

  static const AdherenceCounts empty = AdherenceCounts();

  bool get hasData => scheduled > 0;

  /// 0.0 - 1.0 for rings and bars.
  double? get fraction => percent == null ? null : percent! / 100;

  String get percentLabel => percent == null ? '—' : '${percent!.round()}%';

  factory AdherenceCounts.fromJson(Map<String, dynamic> json) => AdherenceCounts(
        scheduled: json['scheduled'] as int? ?? 0,
        taken: json['taken'] as int? ?? 0,
        skipped: json['skipped'] as int? ?? 0,
        missed: json['missed'] as int? ?? 0,
        percent: (json['percent'] as num?)?.toDouble(),
      );
}

/// One bar/point on a chart: a day, a week or a month.
class AdherencePoint {
  final DateTime start;
  final String label;
  final AdherenceCounts counts;

  const AdherencePoint({required this.start, required this.label, required this.counts});

  factory AdherencePoint.fromJson(Map<String, dynamic> json, {required bool isDaily}) {
    final start = DateLabels.parseApiDate((isDaily ? json['day'] : json['start']) as String);
    return AdherencePoint(
      start: start,
      label: isDaily ? DateLabels.weekdayInitial(start) : (json['label'] as String? ?? ''),
      counts: AdherenceCounts.fromJson(json),
    );
  }
}

class MedicineAdherence {
  final int medicineId;
  final String name;
  final AdherenceCounts counts;

  const MedicineAdherence({required this.medicineId, required this.name, required this.counts});

  factory MedicineAdherence.fromJson(Map<String, dynamic> json) => MedicineAdherence(
        medicineId: json['medicine_id'] as int,
        name: json['name'] as String,
        counts: AdherenceCounts.fromJson(json),
      );
}

class AdherenceSummary {
  final AdherenceCounts overall;
  final AdherenceCounts last7Days;
  final AdherenceCounts last30Days;
  final AdherenceCounts thisWeek;
  final AdherenceCounts thisMonth;
  final List<AdherencePoint> daily; // last 30 days, oldest first
  final List<AdherencePoint> weekly; // last 8 weeks
  final List<AdherencePoint> monthly; // last 6 months
  final List<MedicineAdherence> byMedicine;
  final int streakDays;
  final DateTime? trackingSince;

  const AdherenceSummary({
    required this.overall,
    required this.last7Days,
    required this.last30Days,
    required this.thisWeek,
    required this.thisMonth,
    required this.daily,
    required this.weekly,
    required this.monthly,
    required this.byMedicine,
    required this.streakDays,
    required this.trackingSince,
  });

  bool get hasData => overall.hasData;

  factory AdherenceSummary.fromJson(Map<String, dynamic> json) {
    AdherenceCounts counts(String key) => AdherenceCounts.fromJson(json[key] as Map<String, dynamic>? ?? const {});
    List<AdherencePoint> points(String key, bool daily) => [
          for (final p in (json[key] as List? ?? const []))
            AdherencePoint.fromJson(p as Map<String, dynamic>, isDaily: daily),
        ];
    return AdherenceSummary(
      overall: counts('overall'),
      last7Days: counts('last_7_days'),
      last30Days: counts('last_30_days'),
      thisWeek: counts('this_week'),
      thisMonth: counts('this_month'),
      daily: points('daily', true),
      weekly: points('weekly', false),
      monthly: points('monthly', false),
      byMedicine: [
        for (final m in (json['by_medicine'] as List? ?? const []))
          MedicineAdherence.fromJson(m as Map<String, dynamic>),
      ],
      streakDays: json['streak_days'] as int? ?? 0,
      trackingSince: json['tracking_since'] == null ? null : DateLabels.parseApiDate(json['tracking_since'] as String),
    );
  }
}

/// One row of the dose activity history.
class DoseHistoryRecord {
  final int? doseLogId;
  final int medicineId;
  final String medicineName;
  final ScheduleSlot slot;
  final DateTime doseDate;
  final String scheduledTime; // "HH:MM"
  final DoseLogStatus status;

  /// False when the dose was counted as missed only because nothing was logged.
  final bool logged;
  final DateTime? actedAt;

  const DoseHistoryRecord({
    required this.doseLogId,
    required this.medicineId,
    required this.medicineName,
    required this.slot,
    required this.doseDate,
    required this.scheduledTime,
    required this.status,
    required this.logged,
    required this.actedAt,
  });

  String get scheduledLabel => DateLabels.time12(scheduledTime);

  factory DoseHistoryRecord.fromJson(Map<String, dynamic> json) => DoseHistoryRecord(
        doseLogId: json['dose_log_id'] as int?,
        medicineId: json['medicine_id'] as int,
        medicineName: json['medicine_name'] as String,
        slot: ScheduleSlot.fromApi(json['slot'] as String),
        doseDate: DateLabels.parseApiDate(json['dose_date'] as String),
        scheduledTime: json['scheduled_time'] as String,
        status: DoseLogStatus.fromApi(json['status'] as String),
        logged: json['logged'] as bool? ?? true,
        actedAt: json['acted_at'] == null ? null : DateTime.parse(json['acted_at'] as String).toLocal(),
      );
}
