import '../utils/date_labels.dart';
import 'care_models.dart' show MedicineForm;
import 'medication_models.dart';

/// Models for Week 6: stock levels, refill status, stock history, and the
/// combined "today" response the dashboard uses.

enum StockLevel {
  noStock('no_stock'),
  ok('ok'),
  low('low'),
  out('out');

  final String api;
  const StockLevel(this.api);

  static StockLevel fromApi(String value) =>
      StockLevel.values.firstWhere((l) => l.api == value, orElse: () => StockLevel.noStock);
}

DateTime? _optionalDate(Object? value) =>
    value == null ? null : DateLabels.parseApiDate(value as String);

class StockRecord {
  final int medicineId;
  final String medicineName;
  final String? strength;
  final MedicineForm form;
  final double doseAmount;
  final int dosesPerDay;
  final bool hasStock;
  final double? quantity;
  final StockUnit unit;
  final double? lowStockThreshold;
  final int remindBeforeDays;
  final DateTime? expiryDate;
  final StockLevel level;
  final bool refillDue;
  final bool needsAttention;
  final bool snoozed;
  final DateTime? snoozedUntil;
  final DateTime? runoutDate;
  final int? daysLeft;
  final DateTime? reminderDate;
  final bool courseCovered;

  // Week 11: medicineName/strength = the brand actually bought; these keep the prescription visible.
  final String? prescribedName;
  final String? prescribedStrength;
  final String? genericName;
  final bool brandChanged;

  const StockRecord({
    required this.medicineId,
    required this.medicineName,
    required this.strength,
    required this.form,
    required this.doseAmount,
    required this.dosesPerDay,
    required this.hasStock,
    required this.quantity,
    required this.unit,
    required this.lowStockThreshold,
    required this.remindBeforeDays,
    required this.expiryDate,
    required this.level,
    required this.refillDue,
    required this.needsAttention,
    required this.snoozed,
    required this.snoozedUntil,
    required this.runoutDate,
    required this.daysLeft,
    required this.reminderDate,
    required this.courseCovered,
    this.prescribedName,
    this.prescribedStrength,
    this.genericName,
    this.brandChanged = false,
  });

  /// "Generic: Paracetamol • Prescribed as Napa 500 mg" (null when there is nothing to add).
  String? get brandNote {
    final parts = [
      if (genericName != null && genericName!.isNotEmpty) 'Generic: $genericName',
      if (brandChanged) 'Prescribed as $prescribedLabel',
    ];
    return parts.isEmpty ? null : parts.join(' • ');
  }

  String get prescribedLabel =>
      [prescribedName ?? medicineName, if (prescribedStrength != null && prescribedStrength!.isNotEmpty) prescribedStrength!].join(' ');

  String get detailLine =>
      [if (strength != null && strength!.isNotEmpty) strength!, form.label].join(' • ');

  String get quantityLabel => hasStock ? unit.phrase(quantity ?? 0) : 'No stock entered';

  String get doseLabel => '${unit.phrase(doseAmount)} per dose';

  /// Short status for chips.
  String get statusLabel {
    if (!hasStock) return 'Not set up';
    if (level == StockLevel.out) return 'Out of stock';
    if (level == StockLevel.low) return 'Low stock';
    if (refillDue) return 'Refill soon';
    return 'In stock';
  }

  /// One line about how long the stock will last.
  String get lastsLabel {
    if (!hasStock) return 'Enter your stock to track refills.';
    if (courseCovered) return 'Enough for the whole course.';
    final days = daysLeft;
    if (days == null) return 'Plenty of stock for now.';
    if (days <= 0) return 'Runs out today.';
    return days == 1 ? 'About 1 day left.' : 'About $days days left.';
  }

  factory StockRecord.fromJson(Map<String, dynamic> json) => StockRecord(
        medicineId: json['medicine_id'] as int,
        medicineName: json['medicine_name'] as String,
        strength: json['strength'] as String?,
        form: medicineFormFromApi(json['form'] as String),
        doseAmount: (json['dose_amount'] as num).toDouble(),
        dosesPerDay: json['doses_per_day'] as int,
        hasStock: json['has_stock'] as bool,
        quantity: (json['quantity'] as num?)?.toDouble(),
        unit: json['unit'] == null
            ? StockUnit.forForm(medicineFormFromApi(json['form'] as String))
            : StockUnit.fromApi(json['unit'] as String),
        lowStockThreshold: (json['low_stock_threshold'] as num?)?.toDouble(),
        remindBeforeDays: json['remind_before_days'] as int? ?? 3,
        expiryDate: _optionalDate(json['expiry_date']),
        level: StockLevel.fromApi(json['level'] as String),
        refillDue: json['refill_due'] as bool? ?? false,
        needsAttention: json['needs_attention'] as bool? ?? false,
        snoozed: json['snoozed'] as bool? ?? false,
        snoozedUntil: _optionalDate(json['snoozed_until']),
        runoutDate: _optionalDate(json['estimated_runout_date']),
        daysLeft: json['days_left'] as int?,
        reminderDate: _optionalDate(json['refill_reminder_date']),
        courseCovered: json['course_covered'] as bool? ?? false,
        prescribedName: json['prescribed_name'] as String?,
        prescribedStrength: json['prescribed_strength'] as String?,
        genericName: json['generic_name'] as String?,
        brandChanged: json['brand_changed'] as bool? ?? false,
      );
}

class StockMovementRecord {
  final int id;
  final double change;
  final double quantityAfter;
  final String reason; // initial | refill | adjustment | dose | dose_undo
  final String? note;
  final DateTime? createdAt;

  const StockMovementRecord({
    required this.id,
    required this.change,
    required this.quantityAfter,
    required this.reason,
    required this.note,
    required this.createdAt,
  });

  String get reasonLabel {
    switch (reason) {
      case 'initial':
        return 'Stock added';
      case 'refill':
        return 'Refill';
      case 'adjustment':
        return 'Stock corrected';
      case 'dose':
        return 'Dose taken';
      case 'dose_undo':
        return 'Dose un-marked';
      default:
        return 'Stock updated';
    }
  }

  factory StockMovementRecord.fromJson(Map<String, dynamic> json) => StockMovementRecord(
        id: json['id'] as int,
        change: (json['change'] as num).toDouble(),
        quantityAfter: (json['quantity_after'] as num).toDouble(),
        reason: json['reason'] as String,
        note: json['note'] as String?,
        createdAt: json['created_at'] == null ? null : DateTime.parse(json['created_at'] as String).toLocal(),
      );
}

/// One dose on today's schedule, as returned by the backend.
class DoseRecord {
  final int medicineId;
  final String name;
  final String? strength;
  final double doseAmount;
  final StockUnit unit;
  final ScheduleSlot slot;
  final String time; // "HH:MM"
  final FoodInstruction food;
  final bool taken;
  final int? doseLogId;

  /// pending | taken | skipped | missed (Week 9).
  final String status;

  // Week 11: `name` is the brand actually taken.
  final String? prescribedName;
  final String? prescribedStrength;
  final String? genericName;
  final bool brandChanged;

  const DoseRecord({
    required this.medicineId,
    required this.name,
    required this.strength,
    required this.doseAmount,
    required this.unit,
    required this.slot,
    required this.time,
    required this.food,
    required this.taken,
    required this.doseLogId,
    this.status = 'pending',
    this.prescribedName,
    this.prescribedStrength,
    this.genericName,
    this.brandChanged = false,
  });

  factory DoseRecord.fromJson(Map<String, dynamic> json) => DoseRecord(
        medicineId: json['medicine_id'] as int,
        name: json['medicine_name'] as String,
        strength: json['strength'] as String?,
        doseAmount: (json['dose_amount'] as num).toDouble(),
        unit: StockUnit.fromApi(json['unit'] as String?),
        slot: ScheduleSlot.fromApi(json['slot'] as String),
        time: json['dose_time'] as String,
        food: FoodInstruction.fromApi(json['food_instruction'] as String),
        taken: json['taken'] as bool,
        doseLogId: json['dose_log_id'] as int?,
        status: (json['status'] as String?) ?? ((json['taken'] as bool) ? 'taken' : 'pending'),
        prescribedName: json['prescribed_name'] as String?,
        prescribedStrength: json['prescribed_strength'] as String?,
        genericName: json['generic_name'] as String?,
        brandChanged: json['brand_changed'] as bool? ?? false,
      );
}

class ActivityRecord {
  final String title;
  final DateTime? at;

  const ActivityRecord({required this.title, required this.at});

  factory ActivityRecord.fromJson(Map<String, dynamic> json) => ActivityRecord(
        title: json['title'] as String,
        at: json['at'] == null ? null : DateTime.parse(json['at'] as String).toLocal(),
      );
}

class DashboardToday {
  final DateTime date;
  final List<DoseRecord> doses;
  final int activeMedicineCount;
  final int needsAttentionCount;
  final List<ActivityRecord> recentActivity;

  const DashboardToday({
    required this.date,
    required this.doses,
    required this.activeMedicineCount,
    required this.needsAttentionCount,
    required this.recentActivity,
  });

  factory DashboardToday.fromJson(Map<String, dynamic> json) => DashboardToday(
        date: DateLabels.parseApiDate(json['for_date'] as String),
        doses: [
          for (final d in (json['doses'] as List? ?? const []))
            DoseRecord.fromJson(d as Map<String, dynamic>),
        ],
        activeMedicineCount: json['active_medicine_count'] as int? ?? 0,
        needsAttentionCount: json['needs_attention_count'] as int? ?? 0,
        recentActivity: [
          for (final a in (json['recent_activity'] as List? ?? const []))
            ActivityRecord.fromJson(a as Map<String, dynamic>),
        ],
      );
}
