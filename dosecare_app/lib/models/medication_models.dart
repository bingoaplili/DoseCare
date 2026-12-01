import 'package:flutter/material.dart';

import '../utils/date_labels.dart';
import 'care_models.dart' show MedicineForm;

/// Models for Week 5: doctors, medical fields, prescriptions, medicines and
/// their Morning / Afternoon / Night schedules. Names end in "Record" for
/// data read from the backend and "Draft" for data being entered, so they
/// never clash with the older in-memory models in care_models.dart.

/// "08:30" style text the backend uses for times.
String formatHm(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

/// 1 -> "1", 0.5 -> "0.5", 2.25 -> "2.25".
String formatAmount(double value) {
  final fixed = value.toStringAsFixed(2);
  return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
}

enum ScheduleSlot {
  morning('morning', 'Morning', Icons.wb_twilight_rounded, 8, 4, 11),
  afternoon('afternoon', 'Afternoon', Icons.wb_sunny_rounded, 14, 12, 17),
  night('night', 'Night', Icons.nightlight_round, 21, 18, 23),
  // Free-time doses for four-times-daily and custom schedules: any time of day.
  extra1('extra1', 'Extra dose 1', Icons.access_time_rounded, 17, 0, 23),
  extra2('extra2', 'Extra dose 2', Icons.access_time_rounded, 12, 0, 23),
  extra3('extra3', 'Extra dose 3', Icons.access_time_rounded, 22, 0, 23);

  final String api;
  final String label;
  final IconData icon;
  final int defaultHour;
  final int windowStartHour; // first hour allowed (inclusive)
  final int windowEndHour; // last hour allowed (inclusive, up to :59)

  const ScheduleSlot(
    this.api,
    this.label,
    this.icon,
    this.defaultHour,
    this.windowStartHour,
    this.windowEndHour,
  );

  TimeOfDay get defaultTime => TimeOfDay(hour: defaultHour, minute: 0);

  bool contains(TimeOfDay time) => time.hour >= windowStartHour && time.hour <= windowEndHour;

  String get windowLabel =>
      '${DateLabels.clock12(windowStartHour, 0)} and ${DateLabels.clock12(windowEndHour, 59)}';

  static ScheduleSlot fromApi(String value) =>
      ScheduleSlot.values.firstWhere((s) => s.api == value, orElse: () => ScheduleSlot.morning);
}

enum FoodInstruction {
  beforeFood('before_food', 'Before food'),
  afterFood('after_food', 'After food'),
  withFood('with_food', 'With food'),
  noPreference('any', 'No preference');

  final String api;
  final String label;
  const FoodInstruction(this.api, this.label);

  static FoodInstruction fromApi(String value) =>
      FoodInstruction.values.firstWhere((f) => f.api == value, orElse: () => FoodInstruction.noPreference);
}

enum DoseFrequency {
  onceDaily('once_daily', 'Once daily', [ScheduleSlot.morning]),
  twiceDaily('twice_daily', 'Twice daily', [ScheduleSlot.morning, ScheduleSlot.night]),
  threeTimesDaily(
    'three_times_daily',
    'Three times daily',
    [ScheduleSlot.morning, ScheduleSlot.afternoon, ScheduleSlot.night],
  ),
  fourTimesDaily(
    'four_times_daily',
    'Four times daily',
    [ScheduleSlot.morning, ScheduleSlot.afternoon, ScheduleSlot.extra1, ScheduleSlot.night],
  ),
  custom('custom', 'Custom', <ScheduleSlot>[]);

  final String api;
  final String label;
  final List<ScheduleSlot> presetSlots;
  const DoseFrequency(this.api, this.label, this.presetSlots);
}

enum StockUnit {
  tablets('tablets', 'tablets', 'tablet'),
  capsules('capsules', 'capsules', 'capsule'),
  ml('ml', 'ml', 'ml'),
  drops('drops', 'drops', 'drop'),
  units('units', 'units', 'unit');

  final String api;
  final String plural;
  final String singular;
  const StockUnit(this.api, this.plural, this.singular);

  /// "1 tablet", "2 tablets", "5 ml".
  String phrase(double amount) => '${formatAmount(amount)} ${amount == 1 ? singular : plural}';

  static StockUnit fromApi(String? value) =>
      StockUnit.values.firstWhere((u) => u.api == value, orElse: () => StockUnit.units);

  /// The unit that normally goes with a medicine form.
  static StockUnit forForm(MedicineForm form) {
    switch (form) {
      case MedicineForm.tablet:
        return StockUnit.tablets;
      case MedicineForm.capsule:
        return StockUnit.capsules;
      case MedicineForm.liquid:
        return StockUnit.ml;
      case MedicineForm.topical:
      case MedicineForm.other:
        return StockUnit.units;
    }
  }
}

MedicineForm medicineFormFromApi(String value) =>
    MedicineForm.values.firstWhere((f) => f.name == value, orElse: () => MedicineForm.other);

// ---------------------------------------------------------------------------
// Read from the backend
// ---------------------------------------------------------------------------

class FieldRecord {
  final int id;
  final String name;
  final String? description;

  const FieldRecord({required this.id, required this.name, this.description});

  factory FieldRecord.fromJson(Map<String, dynamic> json) => FieldRecord(
        id: json['id'] as int,
        name: json['name'] as String,
        description: json['description'] as String?,
      );
}

class DoctorRecord {
  final int id;
  final String name;
  final int? fieldId;
  final String? hospital;

  // Week 8 (Doctor Organiser). All optional so older call sites keep working.
  final String? specialization;
  final String? phone;
  final String? email;
  final String? address;
  final String? notes;
  final String? fieldName;
  final int appointmentCount;
  final int prescriptionCount;

  const DoctorRecord({
    required this.id,
    required this.name,
    this.fieldId,
    this.hospital,
    this.specialization,
    this.phone,
    this.email,
    this.address,
    this.notes,
    this.fieldName,
    this.appointmentCount = 0,
    this.prescriptionCount = 0,
  });

  /// "Cardiology • City Hospital" style line for lists.
  String get subtitle => [
        if (specialization != null && specialization!.isNotEmpty)
          specialization!
        else if (fieldName != null)
          fieldName!,
        if (hospital != null && hospital!.isNotEmpty) hospital!,
      ].join(' • ');

  factory DoctorRecord.fromJson(Map<String, dynamic> json) => DoctorRecord(
        id: json['id'] as int,
        name: json['name'] as String,
        fieldId: json['field_id'] as int?,
        hospital: json['hospital'] as String?,
        specialization: json['specialization'] as String?,
        phone: json['phone'] as String?,
        email: json['email'] as String?,
        address: json['address'] as String?,
        notes: json['notes'] as String?,
        fieldName: json['field_name'] as String?,
        appointmentCount: json['appointment_count'] as int? ?? 0,
        prescriptionCount: json['prescription_count'] as int? ?? 0,
      );
}

class ScheduleEntry {
  final int id;
  final ScheduleSlot slot;
  final String time; // "HH:MM"
  final FoodInstruction food;

  const ScheduleEntry({
    required this.id,
    required this.slot,
    required this.time,
    required this.food,
  });

  String get timeLabel => DateLabels.time12(time);

  factory ScheduleEntry.fromJson(Map<String, dynamic> json) => ScheduleEntry(
        id: json['id'] as int,
        slot: ScheduleSlot.fromApi(json['slot'] as String),
        time: json['dose_time'] as String,
        food: FoodInstruction.fromApi(json['food_instruction'] as String),
      );
}

class MedicineRecord {
  final int id;
  final int prescriptionId;
  final String name;
  final String? strength;
  final MedicineForm form;
  final double doseAmount;
  final int? durationDays;
  final List<int> repeatDays; // Monday = 0 ... Sunday = 6; empty = every day
  final DateTime startDate;
  final DateTime? endDate;
  final String? notes;
  final List<ScheduleEntry> schedules;

  // Week 11: `name` / `strength` are what the doctor PRESCRIBED. The brand the
  // patient actually bought is kept separately.
  final String? genericName;
  final int? prescribedBrandId;
  final int? purchasedBrandId;
  final String? purchasedBrandName;
  final String? purchasedStrength;
  final bool brandChanged;
  final DateTime? pausedSince; // set while this medicine's reminders are paused

  bool get isPaused => pausedSince != null;

  const MedicineRecord({
    required this.id,
    required this.prescriptionId,
    required this.name,
    required this.strength,
    required this.form,
    required this.doseAmount,
    required this.durationDays,
    required this.repeatDays,
    required this.startDate,
    required this.endDate,
    required this.notes,
    required this.schedules,
    this.genericName,
    this.prescribedBrandId,
    this.purchasedBrandId,
    this.purchasedBrandName,
    this.purchasedStrength,
    this.brandChanged = false,
    this.pausedSince,
  });

  /// "Napa 500 mg": the medicine exactly as prescribed.
  String get prescribedLabel => [name, if (strength != null && strength!.isNotEmpty) strength!].join(' ');

  /// The brand being taken, e.g. "Ace 500 mg" (the prescribed one if nothing else was bought).
  String get takingLabel {
    final bought = purchasedBrandName;
    if (bought == null || bought.isEmpty) return prescribedLabel;
    final s = purchasedStrength ?? strength;
    return [bought, if (s != null && s.isNotEmpty) s].join(' ');
  }

  /// "Generic: Paracetamol • Prescribed as Napa 500 mg" (null when there is nothing to add).
  String? get brandNote {
    final parts = [
      if (genericName != null && genericName!.isNotEmpty) 'Generic: $genericName',
      if (brandChanged) 'Prescribed as $prescribedLabel',
    ];
    return parts.isEmpty ? null : parts.join(' • ');
  }

  String get doseLabel => StockUnit.forForm(form).phrase(doseAmount);

  String get detailLine =>
      [if (strength != null && strength!.isNotEmpty) strength!, form.label].join(' • ');

  String get repeatLabel =>
      repeatDays.isEmpty ? 'Every day' : repeatDays.map(DateLabels.weekdayShort).join(', ');

  String get courseLabel {
    final end = endDate;
    if (end == null) return 'Ongoing';
    return '$durationDays ${durationDays == 1 ? 'day' : 'days'} • until ${DateLabels.shortDate(end)}';
  }

  factory MedicineRecord.fromJson(Map<String, dynamic> json) => MedicineRecord(
        id: json['id'] as int,
        prescriptionId: json['prescription_id'] as int,
        name: json['name'] as String,
        strength: json['strength'] as String?,
        form: medicineFormFromApi(json['form'] as String),
        doseAmount: (json['dose_amount'] as num).toDouble(),
        durationDays: json['duration_days'] as int?,
        repeatDays: [for (final d in (json['repeat_days'] as List? ?? const [])) d as int],
        startDate: DateLabels.parseApiDate(json['start_date'] as String),
        endDate: json['end_date'] == null ? null : DateLabels.parseApiDate(json['end_date'] as String),
        notes: json['notes'] as String?,
        schedules: [
          for (final s in (json['schedules'] as List? ?? const []))
            ScheduleEntry.fromJson(s as Map<String, dynamic>),
        ],
        genericName: json['generic_name'] as String?,
        prescribedBrandId: json['prescribed_brand_id'] as int?,
        purchasedBrandId: json['purchased_brand_id'] as int?,
        purchasedBrandName: json['purchased_brand_name'] as String?,
        purchasedStrength: json['purchased_strength'] as String?,
        brandChanged: json['brand_changed'] as bool? ?? false,
        pausedSince: json['paused_since'] == null ? null : DateTime.parse(json['paused_since'] as String),
      );
}

class PrescriptionRecord {
  final int id;
  final String status; // draft | active | completed
  final DateTime prescriptionDate;
  final DateTime startDate;
  final String? notes;
  final int? doctorId;
  final String? doctorName;
  final int? fieldId;
  final String? fieldName;
  final int attachmentCount;
  final List<MedicineRecord> medicines;

  const PrescriptionRecord({
    required this.id,
    required this.status,
    required this.prescriptionDate,
    required this.startDate,
    required this.notes,
    required this.doctorId,
    required this.doctorName,
    required this.fieldId,
    required this.fieldName,
    required this.medicines,
    this.attachmentCount = 0,
  });

  bool get isDraft => status == 'draft';
  bool get isActive => status == 'active';
  bool get isCompleted => status == 'completed';

  String get title => doctorName ?? 'Prescription';

  String get subtitle => [
        if (fieldName != null) fieldName!,
        DateLabels.shortDate(prescriptionDate),
      ].join(' • ');

  factory PrescriptionRecord.fromJson(Map<String, dynamic> json) => PrescriptionRecord(
        id: json['id'] as int,
        status: json['status'] as String,
        prescriptionDate: DateLabels.parseApiDate(json['prescription_date'] as String),
        startDate: DateLabels.parseApiDate(json['start_date'] as String),
        notes: json['notes'] as String?,
        doctorId: json['doctor_id'] as int?,
        doctorName: json['doctor_name'] as String?,
        fieldId: json['field_id'] as int?,
        fieldName: json['field_name'] as String?,
        attachmentCount: json['attachment_count'] as int? ?? 0,
        medicines: [
          for (final m in (json['medicines'] as List? ?? const []))
            MedicineRecord.fromJson(m as Map<String, dynamic>),
        ],
      );
}

// ---------------------------------------------------------------------------
// Entered by the user, sent to the backend
// ---------------------------------------------------------------------------

class StockDraft {
  final double quantity;
  final StockUnit unit;
  final double lowStockThreshold;
  final int remindBeforeDays;
  final DateTime? expiryDate;

  const StockDraft({
    required this.quantity,
    required this.unit,
    this.lowStockThreshold = 5,
    this.remindBeforeDays = 3,
    this.expiryDate,
  });

  Map<String, dynamic> toJson() => {
        'quantity': quantity,
        'unit': unit.api,
        'low_stock_threshold': lowStockThreshold,
        'remind_before_days': remindBeforeDays,
        if (expiryDate != null) 'expiry_date': DateLabels.apiDate(expiryDate!),
      };
}

class MedicineDraft {
  String name;
  String strength;
  MedicineForm form;
  double doseAmount;
  DoseFrequency frequency;
  Set<ScheduleSlot> customSlots;
  Map<ScheduleSlot, TimeOfDay> times;
  FoodInstruction food;
  int? durationDays;
  Set<int> repeatDays; // empty = every day
  String notes;
  StockDraft? stock;

  /// Week 11: the database brand picked for this medicine (null = typed by hand).
  int? brandId;

  /// The brand the patient actually bought ("Different brand?"). Kept apart from [name].
  String purchasedBrandName;
  String purchasedStrength;

  MedicineDraft({
    this.name = '',
    this.strength = '',
    this.form = MedicineForm.tablet,
    this.doseAmount = 1,
    this.frequency = DoseFrequency.onceDaily,
    Set<ScheduleSlot>? customSlots,
    Map<ScheduleSlot, TimeOfDay>? times,
    this.food = FoodInstruction.noPreference,
    this.durationDays,
    Set<int>? repeatDays,
    this.notes = '',
    this.stock,
    this.brandId,
    this.purchasedBrandName = '',
    this.purchasedStrength = '',
  })  : customSlots = customSlots ?? <ScheduleSlot>{},
        times = times ?? <ScheduleSlot, TimeOfDay>{},
        repeatDays = repeatDays ?? <int>{};

  /// The slots this medicine will use, in day order.
  List<ScheduleSlot> get effectiveSlots {
    final slots = frequency == DoseFrequency.custom
        ? customSlots.toList()
        : List<ScheduleSlot>.of(frequency.presetSlots);
    slots.sort((a, b) {
      final ta = timeFor(a), tb = timeFor(b);
      return (ta.hour * 60 + ta.minute).compareTo(tb.hour * 60 + tb.minute); // earliest dose first
    });
    return slots;
  }

  TimeOfDay timeFor(ScheduleSlot slot) => times[slot] ?? slot.defaultTime;

  /// Readable preview, e.g. "Morning 8:00 AM, Night 9:00 PM".
  String get schedulePreview => effectiveSlots
      .map((s) => '${s.label} ${DateLabels.clock12(timeFor(s).hour, timeFor(s).minute)}')
      .join(', ');

  Map<String, dynamic> toJson() {
    final slots = effectiveSlots;
    final repeat = repeatDays.toList()..sort();
    return {
      'name': name.trim(),
      if (brandId != null) 'brand_id': brandId,
      if (purchasedBrandName.trim().isNotEmpty) 'purchased_brand_name': purchasedBrandName.trim(),
      if (purchasedBrandName.trim().isNotEmpty && purchasedStrength.trim().isNotEmpty) 'purchased_strength': purchasedStrength.trim(),
      if (strength.trim().isNotEmpty) 'strength': strength.trim(),
      'form': form.name,
      'dose_amount': doseAmount,
      'frequency': frequency.api,
      if (frequency == DoseFrequency.custom) 'custom_slots': [for (final s in slots) s.api],
      'times': {for (final s in slots) s.api: formatHm(timeFor(s))},
      'food_instruction': food.api,
      if (durationDays != null) 'duration_days': durationDays,
      if (repeat.isNotEmpty) 'repeat_days': repeat,
      if (notes.trim().isNotEmpty) 'notes': notes.trim(),
      if (stock != null) 'initial_stock': stock!.toJson(),
    };
  }

  MedicineDraft copy() => MedicineDraft(
        name: name,
        strength: strength,
        form: form,
        doseAmount: doseAmount,
        frequency: frequency,
        customSlots: Set.of(customSlots),
        times: Map.of(times),
        food: food,
        durationDays: durationDays,
        repeatDays: Set.of(repeatDays),
        notes: notes,
        stock: stock,
        brandId: brandId,
      );
}

class PrescriptionDraft {
  final int? doctorId;
  final int? fieldId;
  final DateTime prescriptionDate;
  final DateTime startDate;
  final String notes;
  final bool asDraft;
  final List<MedicineDraft> medicines;

  const PrescriptionDraft({
    required this.doctorId,
    required this.fieldId,
    required this.prescriptionDate,
    required this.startDate,
    required this.notes,
    required this.asDraft,
    required this.medicines,
  });

  Map<String, dynamic> toJson() => {
        if (doctorId != null) 'doctor_id': doctorId,
        if (fieldId != null) 'field_id': fieldId,
        'prescription_date': DateLabels.apiDate(prescriptionDate),
        'start_date': DateLabels.apiDate(startDate),
        'status': asDraft ? 'draft' : 'active',
        if (notes.trim().isNotEmpty) 'notes': notes.trim(),
        'medicines': [for (final m in medicines) m.toJson()],
      };
}
