import 'package:flutter/material.dart';

/// Records the user enters in the app. They are kept in [CareStore] for the
/// current session only; there is no medicine/prescription API yet.

enum MedicineForm {
  tablet('Tablet', Icons.medication_outlined),
  capsule('Capsule', Icons.vaccines_outlined),
  liquid('Liquid', Icons.water_drop_outlined),
  topical('Topical', Icons.healing_outlined),
  other('Other', Icons.category_outlined);

  final String label;
  final IconData icon;
  const MedicineForm(this.label, this.icon);
}

class Medicine {
  final String id;
  final String name;
  final String strength; // free text, may be empty
  final MedicineForm form;
  final String instructions; // may be empty
  final DateTime addedAt;

  const Medicine({
    required this.id,
    required this.name,
    required this.strength,
    required this.form,
    required this.instructions,
    required this.addedAt,
  });
}

class Prescription {
  final String id;
  final String title;
  final String doctor; // may be empty
  final DateTime issueDate;
  final String notes; // may be empty

  const Prescription({
    required this.id,
    required this.title,
    required this.doctor,
    required this.issueDate,
    required this.notes,
  });
}

enum TimelineKind { medicine, prescription, appointment }

class TimelineEvent {
  final String id;
  final TimelineKind kind;
  final String title;
  final String subtitle;
  final DateTime timestamp;

  const TimelineEvent({
    required this.id,
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.timestamp,
  });
}
