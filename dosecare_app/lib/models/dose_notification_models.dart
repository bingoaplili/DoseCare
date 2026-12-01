/// One notification from GET /reminders/plan. The backend already wrote the text
/// using the ACTIVE medicine name (the purchased brand, or the prescribed name if
/// none was entered), so the phone never has to decide which name to show.
class PlannedNotification {
  final int id;
  final String kind; // 'advance' (one hour before) | 'main' (at the scheduled time)
  final int medicineId;
  final String slot;
  final DateTime doseDate;
  final DateTime fireAt; // device-local wall-clock time
  final String title;
  final String body;
  final String activeName; // e.g. "Ace 500 mg"
  final String? activeStrength;
  final String foodInstruction;
  final String prescribedName; // e.g. "Napa" (reference only, never shown in the alert)
  final int? prescriptionId;

  const PlannedNotification({
    required this.id,
    required this.kind,
    required this.medicineId,
    required this.slot,
    required this.doseDate,
    required this.fireAt,
    required this.title,
    required this.body,
    required this.activeName,
    this.activeStrength,
    this.foodInstruction = 'any',
    required this.prescribedName,
    this.prescriptionId,
  });

  bool get isAdvance => kind == 'advance';

  factory PlannedNotification.fromJson(Map<String, dynamic> json) => PlannedNotification(
        id: json['id'] as int,
        kind: json['kind'] as String,
        medicineId: json['medicine_id'] as int,
        slot: json['slot'] as String,
        doseDate: DateTime.parse(json['dose_date'] as String),
        // "2026-11-22T21:00:00" has no offset, so Dart reads it as local time.
        fireAt: DateTime.parse(json['fire_at'] as String),
        title: json['title'] as String,
        body: json['body'] as String,
        activeName: json['active_name'] as String,
        activeStrength: json['active_strength'] as String?,
        foodInstruction: json['food_instruction'] as String? ?? 'any',
        prescribedName: json['prescribed_name'] as String,
        prescriptionId: json['prescription_id'] as int?,
      );
}
