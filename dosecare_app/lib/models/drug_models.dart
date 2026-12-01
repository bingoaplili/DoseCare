import 'care_models.dart' show MedicineForm;
import 'medication_models.dart';

/// Models for the medicine database, prescription scanning and brand changes.

class DrugBrand {
  final int id;
  final String brandName;
  final String? manufacturer;
  final String? strengthLabel;
  final int genericId;
  final String genericName;
  final String? dosageForm;
  final String? route;
  final bool isCombination;
  final bool verified;

  const DrugBrand({
    required this.id,
    required this.brandName,
    required this.manufacturer,
    required this.strengthLabel,
    required this.genericId,
    required this.genericName,
    required this.dosageForm,
    required this.route,
    required this.isCombination,
    required this.verified,
  });

  /// "Napa 500 mg"
  String get title => [brandName, if (strengthLabel != null && strengthLabel!.isNotEmpty) strengthLabel!].join(' ');

  /// "Generic: Paracetamol • Tablet • Beximco Pharmaceuticals"
  String get detailLine => [
        'Generic: $genericName',
        if (dosageForm != null && dosageForm!.isNotEmpty) dosageForm![0].toUpperCase() + dosageForm!.substring(1),
        if (manufacturer != null && manufacturer!.isNotEmpty) manufacturer!,
      ].join(' • ');

  MedicineForm get form => medicineFormFromApi(const {
        'tablet': 'tablet',
        'capsule': 'capsule',
        'liquid': 'liquid',
        'topical': 'topical',
      }[dosageForm] ?? 'other');

  factory DrugBrand.fromJson(Map<String, dynamic> json) => DrugBrand(
        id: json['id'] as int,
        brandName: json['brand_name'] as String,
        manufacturer: json['manufacturer'] as String?,
        strengthLabel: json['strength_label'] as String?,
        genericId: json['generic_id'] as int,
        genericName: json['generic_name'] as String,
        dosageForm: json['dosage_form'] as String?,
        route: json['route'] as String?,
        isCombination: json['is_combination'] as bool? ?? false,
        verified: json['verified'] as bool? ?? false,
      );
}

class ScanCandidate {
  final int brandId;
  final String brandName;
  final String? strengthLabel;
  final String genericName;
  final String? manufacturer;
  final bool exact;

  const ScanCandidate({
    required this.brandId,
    required this.brandName,
    required this.strengthLabel,
    required this.genericName,
    required this.manufacturer,
    required this.exact,
  });

  String get title => [brandName, if (strengthLabel != null && strengthLabel!.isNotEmpty) strengthLabel!].join(' ');

  factory ScanCandidate.fromJson(Map<String, dynamic> json) => ScanCandidate(
        brandId: json['brand_id'] as int,
        brandName: json['brand_name'] as String,
        strengthLabel: json['strength_label'] as String?,
        genericName: json['generic_name'] as String,
        manufacturer: json['manufacturer'] as String?,
        exact: json['exact'] as bool? ?? false,
      );
}

/// One medicine found in the scanned text. Everything here is a SUGGESTION the
/// user must review; null means "not found in the text", never a guess.
class ScanItem {
  final String rawLine;
  final String? form;
  final double? doseAmount;
  final String? frequency; // once_daily | twice_daily | three_times_daily | custom
  final List<String> customSlots;
  final int? durationDays;
  final String? food;
  final List<String> instructions;
  final String matchStatus; // matched | uncertain | unknown
  final List<ScanCandidate> candidates;
  final ScanCandidate? selected;
  final List<String> uncertainFields;
  final String name;
  final String? strength;

  const ScanItem({
    required this.rawLine,
    required this.name,
    required this.strength,
    required this.form,
    required this.doseAmount,
    required this.frequency,
    required this.customSlots,
    required this.durationDays,
    required this.food,
    required this.instructions,
    required this.matchStatus,
    required this.candidates,
    required this.selected,
    required this.uncertainFields,
  });

  factory ScanItem.fromJson(Map<String, dynamic> json) => ScanItem(
        rawLine: json['raw_line'] as String,
        name: json['name'] as String,
        strength: json['strength'] as String?,
        form: json['form'] as String?,
        doseAmount: (json['dose_amount'] as num?)?.toDouble(),
        frequency: json['frequency'] as String?,
        customSlots: [for (final s in (json['custom_slots'] as List? ?? const [])) s as String],
        durationDays: json['duration_days'] as int?,
        food: json['food_instruction'] as String?,
        instructions: [for (final s in (json['instructions'] as List? ?? const [])) s as String],
        matchStatus: json['match_status'] as String,
        candidates: [
          for (final c in (json['candidates'] as List? ?? const [])) ScanCandidate.fromJson(c as Map<String, dynamic>),
        ],
        selected: json['selected'] == null ? null : ScanCandidate.fromJson(json['selected'] as Map<String, dynamic>),
        uncertainFields: [for (final s in (json['uncertain_fields'] as List? ?? const [])) s as String],
      );
}

class ScanResult {
  final List<ScanItem> items;
  final List<String> unparsedLines;
  final String? doctorName;
  final String notice;

  const ScanResult({required this.items, required this.unparsedLines, required this.doctorName, required this.notice});

  factory ScanResult.fromJson(Map<String, dynamic> json) => ScanResult(
        items: [for (final i in (json['items'] as List? ?? const [])) ScanItem.fromJson(i as Map<String, dynamic>)],
        unparsedLines: [for (final l in (json['unparsed_lines'] as List? ?? const [])) l as String],
        doctorName: json['doctor_name'] as String?,
        notice: json['notice'] as String? ?? '',
      );
}

// ---------------------------------------------------------------------------
// Prescribed vs purchased brand
// ---------------------------------------------------------------------------

class BrandState {
  final int medicineId;
  final String prescribedName;
  final String? prescribedStrength;
  final int? prescribedBrandId;
  final String? genericName;
  final int? purchasedBrandId;
  final String? purchasedBrandName;
  final String? purchasedStrength;
  final String displayName;
  final bool brandChanged;

  const BrandState({
    required this.medicineId,
    required this.prescribedName,
    required this.prescribedStrength,
    required this.prescribedBrandId,
    required this.genericName,
    required this.purchasedBrandId,
    required this.purchasedBrandName,
    required this.purchasedStrength,
    required this.displayName,
    required this.brandChanged,
  });

  String get prescribedLabel =>
      [prescribedName, if (prescribedStrength != null && prescribedStrength!.isNotEmpty) prescribedStrength!].join(' ');

  String? get purchasedLabel => purchasedBrandName == null
      ? null
      : [purchasedBrandName!, if ((purchasedStrength ?? prescribedStrength) != null) (purchasedStrength ?? prescribedStrength)!].join(' ');

  factory BrandState.fromJson(Map<String, dynamic> json) => BrandState(
        medicineId: json['medicine_id'] as int,
        prescribedName: json['prescribed_name'] as String,
        prescribedStrength: json['prescribed_strength'] as String?,
        prescribedBrandId: json['prescribed_brand_id'] as int?,
        genericName: json['generic_name'] as String?,
        purchasedBrandId: json['purchased_brand_id'] as int?,
        purchasedBrandName: json['purchased_brand_name'] as String?,
        purchasedStrength: json['purchased_strength'] as String?,
        displayName: json['display_name'] as String,
        brandChanged: json['brand_changed'] as bool? ?? false,
      );
}

class BrandHistoryItem {
  final String event; // prescribed | purchased | changed
  final String brandName;
  final String? strength;
  final String? genericName;
  final String? note;
  final DateTime? createdAt;

  const BrandHistoryItem({
    required this.event,
    required this.brandName,
    required this.strength,
    required this.genericName,
    required this.note,
    required this.createdAt,
  });

  String get eventLabel {
    switch (event) {
      case 'prescribed':
        return 'Prescribed';
      case 'purchased':
        return 'Bought';
      default:
        return 'Changed to';
    }
  }

  factory BrandHistoryItem.fromJson(Map<String, dynamic> json) => BrandHistoryItem(
        event: json['event'] as String,
        brandName: json['brand_name'] as String,
        strength: json['strength'] as String?,
        genericName: json['generic_name'] as String?,
        note: json['note'] as String?,
        createdAt: json['created_at'] == null ? null : DateTime.parse(json['created_at'] as String).toLocal(),
      );
}
