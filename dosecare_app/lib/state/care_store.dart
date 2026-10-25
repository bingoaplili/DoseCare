import 'package:flutter/foundation.dart';
import '../models/care_models.dart';

/// Holds the medicines and prescriptions the user adds while the app is open.
/// Created once by the dashboard shell and shared with the tab screens, so
/// no extra state-management package is needed.
///
/// NOT persisted: closing or logging out clears it. When the medicine and
/// prescription APIs exist, replace the in-memory lists with repository calls.
class CareStore extends ChangeNotifier {
  final List<Medicine> _medicines = [];
  final List<Prescription> _prescriptions = [];

  List<Medicine> get medicines => List.unmodifiable(_medicines);
  List<Prescription> get prescriptions => List.unmodifiable(_prescriptions);

  String _newId() => DateTime.now().microsecondsSinceEpoch.toString();

  void addMedicine({
    required String name,
    String strength = '',
    required MedicineForm form,
    String instructions = '',
  }) {
    _medicines.insert(
      0,
      Medicine(
        id: _newId(),
        name: name.trim(),
        strength: strength.trim(),
        form: form,
        instructions: instructions.trim(),
        addedAt: DateTime.now(),
      ),
    );
    notifyListeners();
  }

  void removeMedicine(String id) {
    _medicines.removeWhere((m) => m.id == id);
    notifyListeners();
  }

  void addPrescription({
    required String title,
    String doctor = '',
    required DateTime issueDate,
    String notes = '',
  }) {
    _prescriptions.add(
      Prescription(
        id: _newId(),
        title: title.trim(),
        doctor: doctor.trim(),
        issueDate: issueDate,
        notes: notes.trim(),
      ),
    );
    _prescriptions.sort((a, b) => b.issueDate.compareTo(a.issueDate));
    notifyListeners();
  }

  void removePrescription(String id) {
    _prescriptions.removeWhere((p) => p.id == id);
    notifyListeners();
  }

  /// Everything the user has recorded, newest first.
  List<TimelineEvent> get events {
    final list = <TimelineEvent>[
      for (final m in _medicines)
        TimelineEvent(
          id: 'm${m.id}',
          kind: TimelineKind.medicine,
          title: '${m.name} added',
          subtitle:
              [m.strength, m.form.label].where((s) => s.isNotEmpty).join(' • '),
          timestamp: m.addedAt,
        ),
      for (final p in _prescriptions)
        TimelineEvent(
          id: 'p${p.id}',
          kind: TimelineKind.prescription,
          title: p.title,
          subtitle: p.doctor.isEmpty
              ? 'Prescription recorded'
              : 'Prescribed by ${p.doctor}',
          timestamp: p.issueDate,
        ),
    ];
    list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return list;
  }
}
