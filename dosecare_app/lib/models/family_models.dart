/// Family sharing (view-only). Permissions are chosen by the OWNER and enforced by the backend.

const Map<String, String> familyPermissionLabels = {
  'medicines': 'Active medicine names',
  'prescribed': 'Medicine the doctor prescribed',
  'schedule': 'Doses and reminder times',
  'instructions': 'Instructions and notes',
  'adherence': 'Adherence history',
  'prescriptions': 'Prescription date and doctor',
};

class FamilyShare {
  final int id;
  final String status; // pending | accepted | rejected | cancelled | revoked
  final List<String> permissions;
  final String? inviteeEmail; // owner's view
  final String? ownerName; // family member's view
  final String? viewerName; // owner's view, once accepted

  const FamilyShare({
    required this.id,
    required this.status,
    required this.permissions,
    this.inviteeEmail,
    this.ownerName,
    this.viewerName,
  });

  bool get isPending => status == 'pending';
  bool get isAccepted => status == 'accepted';
  bool get isActive => isPending || isAccepted;

  factory FamilyShare.fromJson(Map<String, dynamic> json) => FamilyShare(
        id: json['id'] as int,
        status: json['status'] as String,
        permissions: (json['permissions'] as List).cast<String>(),
        inviteeEmail: json['invitee_email'] as String?,
        ownerName: json['owner_name'] as String?,
        viewerName: json['viewer_name'] as String?,
      );
}

/// A medicine as the owner chose to share it. Fields the owner did not share are null.
class SharedMedicine {
  final String? activeName; // purchased brand, or the prescribed name if none was entered
  final String? activeStrength;
  final String? prescribedName;
  final String? prescribedStrength;
  final String? genericName;
  final bool brandChanged;
  final double? doseAmount;
  final String? form;
  final List<String> reminderTimes; // e.g. "night 21:00"
  final String? notes;

  const SharedMedicine({
    this.activeName,
    this.activeStrength,
    this.prescribedName,
    this.prescribedStrength,
    this.genericName,
    this.brandChanged = false,
    this.doseAmount,
    this.form,
    this.reminderTimes = const [],
    this.notes,
  });

  String get activeLabel => [activeName ?? 'Medicine', if ((activeStrength ?? '').isNotEmpty) activeStrength!].join(' ');
  String? get prescribedLabel => prescribedName == null
      ? null
      : [prescribedName!, if ((prescribedStrength ?? '').isNotEmpty) prescribedStrength!].join(' ');

  factory SharedMedicine.fromJson(Map<String, dynamic> json) => SharedMedicine(
        activeName: json['active_name'] as String?,
        activeStrength: json['active_strength'] as String?,
        prescribedName: json['prescribed_name'] as String?,
        prescribedStrength: json['prescribed_strength'] as String?,
        genericName: json['generic_name'] as String?,
        brandChanged: json['brand_changed'] as bool? ?? false,
        doseAmount: (json['dose_amount'] as num?)?.toDouble(),
        form: json['form'] as String?,
        reminderTimes: ((json['reminder_times'] as List?) ?? const [])
            .map((e) => '${(e as Map)['slot']} ${e['time']}')
            .toList(),
        notes: json['notes'] as String?,
      );
}

class SharedDose {
  final String medicineName; // the brand that was active on that date
  final DateTime date;
  final String time;
  final String status; // taken | skipped | missed

  const SharedDose({required this.medicineName, required this.date, required this.time, required this.status});

  factory SharedDose.fromJson(Map<String, dynamic> json) => SharedDose(
        medicineName: json['medicine_name'] as String,
        date: DateTime.parse(json['dose_date'] as String),
        time: json['scheduled_time'] as String,
        status: json['status'] as String,
      );
}
