/// View-models for the Dashboard. These are NOT database tables.
/// Dose schedules do not exist in the backend yet, so the Today tab shows
/// its empty state until a schedule source is connected.

enum DoseStatus { taken, next, upcoming }

enum DoseSlot { morning, midday, evening, night }

class DoseItem {
  final String id;
  final String time; // display text, e.g. "12:30 PM"
  final String medicineName;
  final String strength;
  final String instruction;
  final String tag; // e.g. "With Meal"
  final DoseSlot slot;
  final DoseStatus status;
  final String? takenAtLabel;
  final String? countdownLabel;

  const DoseItem({
    required this.id,
    required this.time,
    required this.medicineName,
    required this.strength,
    required this.instruction,
    required this.tag,
    required this.slot,
    required this.status,
    this.takenAtLabel,
    this.countdownLabel,
  });

  DoseItem copyWith({DoseStatus? status, String? takenAtLabel}) => DoseItem(
        id: id,
        time: time,
        medicineName: medicineName,
        strength: strength,
        instruction: instruction,
        tag: tag,
        slot: slot,
        status: status ?? this.status,
        takenAtLabel: takenAtLabel ?? this.takenAtLabel,
        countdownLabel: countdownLabel,
      );
}

class RefillAlert {
  final String medicineName;
  final String daysLeftLabel;
  final String message;

  const RefillAlert({
    required this.medicineName,
    required this.daysLeftLabel,
    required this.message,
  });
}

class DashboardSummary {
  final List<DoseItem> doses;
  final RefillAlert? refill;

  const DashboardSummary({this.doses = const [], this.refill});

  bool get isEmpty => doses.isEmpty && refill == null;
  int get total => doses.length;
  int get taken => doses.where((d) => d.status == DoseStatus.taken).length;
  int get left => total - taken;
  int get percent => total == 0 ? 0 : (taken * 100 / total).round();

  DoseItem? get nextDose {
    for (final d in doses) {
      if (d.status == DoseStatus.next) return d;
    }
    return null;
  }

  /// Marks one dose as taken and promotes the next upcoming dose.
  DashboardSummary markTaken(String id) {
    var updated = [
      for (final d in doses)
        d.id == id
            ? d.copyWith(
                status: DoseStatus.taken, takenAtLabel: 'Taken just now')
            : d,
    ];
    if (!updated.any((d) => d.status == DoseStatus.next)) {
      final i = updated.indexWhere((d) => d.status == DoseStatus.upcoming);
      if (i != -1) {
        updated = [...updated]..[i] =
            updated[i].copyWith(status: DoseStatus.next);
      }
    }
    return DashboardSummary(doses: updated, refill: refill);
  }
}

/// Everything the Today tab needs from the dashboard data source.
class DashboardData {
  final DashboardSummary summary;
  const DashboardData({this.summary = const DashboardSummary()});

  DashboardData copyWith({DashboardSummary? summary}) =>
      DashboardData(summary: summary ?? this.summary);
}
