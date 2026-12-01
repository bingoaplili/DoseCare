import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/dashboard_summary.dart';
import '../models/medication_models.dart';
import '../models/stock_models.dart';
import '../services/api_service.dart';
import '../services/dashboard_service.dart';
import '../services/dose_service.dart';
import '../services/dose_notification_actions.dart';
import '../services/medication_service.dart';
import '../services/stock_service.dart';
import '../utils/app_copy.dart';
import '../utils/dashboard_mapper.dart';

/// Holds everything the Medicines, Rx Stocks and Today tabs show, loaded
/// from the backend. Created once by the app shell and shared with the tabs
/// (no extra state-management package needed). Call [refresh] after any
/// change to reload everything in one go.
class CareController extends ChangeNotifier {
  final MedicationService _medication;
  final StockService _stock;
  final DoseService _dose;
  final DashboardService _dashboard;

  CareController({
    MedicationService? medication,
    StockService? stock,
    DoseService? dose,
    DashboardService? dashboard,
  })  : _medication = medication ?? MedicationService(),
        _stock = stock ?? StockService(),
        _dose = dose ?? DoseService(),
        _dashboard = dashboard ?? DashboardService();

  DashboardSummary summary = DashboardSummary.empty;
  List<PrescriptionRecord> prescriptions = const [];
  List<StockRecord> stocks = const [];

  bool isLoading = false;
  bool hasLoaded = false;

  /// Increases every time fresh data arrives. Screens that show data derived
  /// from dose logs (the adherence dashboard) reload when it changes.
  int dataVersion = 0;
  String? errorMessage;

  /// True when the saved login is no longer accepted by the server.
  bool sessionExpired = false;

  bool _loadingNow = false;
  bool _refreshQueued = false;
  bool _disposed = false;

  int get needsAttentionCount => stocks.where((s) => s.needsAttention).length;

  /// Distinct medicine names used before, for the "smart suggestions".
  List<String> get knownMedicineNames {
    final seen = <String>{};
    final names = <String>[];
    for (final p in prescriptions) {
      for (final m in p.medicines) {
        if (seen.add(m.name.toLowerCase())) names.add(m.name);
      }
    }
    return names;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _handleError(Object error) {
    if (error is ApiException) {
      errorMessage = error.message;
      if (error.statusCode == 401) sessionExpired = true;
    } else {
      errorMessage = AppCopy.requestFailed;
    }
  }

  Future<void> refresh() async {
    if (_loadingNow) {
      _refreshQueued = true; // reload again once the current load finishes
      return;
    }
    _loadingNow = true;
    isLoading = true;
    _notify();

    try {
      final day = DateTime.now();
      final todayFuture = _dashboard.fetchToday(day);
      final prescriptionsFuture = _medication.prescriptions();
      final stocksFuture = _stock.stocks(day);
      await Future.wait([todayFuture, prescriptionsFuture, stocksFuture]);

      summary = summaryFromToday(await todayFuture, DateTime.now());
      prescriptions = await prescriptionsFuture;
      stocks = await stocksFuture;
      errorMessage = null;
      hasLoaded = true;
      dataVersion++;
    } catch (error) {
      _handleError(error);
    } finally {
      _loadingNow = false;
      isLoading = false;
      _notify();
      if (_refreshQueued && !_disposed) {
        _refreshQueued = false;
        unawaited(refresh());
      }
    }
  }

  /// Marks a dose as taken. Returns an error message, or null on success.
  Future<String?> markDoseTaken(ScheduledDose dose) async {
    final medicineId = dose.medicineId;
    final slot = dose.slot;
    if (medicineId == null || slot == null) return AppCopy.requestFailed;
    try {
      await _dose.take(medicineId: medicineId, slot: slot, day: DateTime.now());
      await cancelDoseReminders(
        medicineId: medicineId,
        slot: slot,
        doseDate: DateTime.now(),
      );
      await refresh();
      return null;
    } catch (error) {
      _handleError(error);
      _notify();
      await refresh();
      return error is ApiException ? error.message : AppCopy.requestFailed;
    }
  }

  /// Week 9: logs a dose as 'skipped' or 'missed' (or 'taken').
  /// Returns an error message, or null on success.
  Future<String?> logDose(ScheduledDose dose, String status) async {
    final medicineId = dose.medicineId;
    final slot = dose.slot;
    if (medicineId == null || slot == null) return AppCopy.requestFailed;
    try {
      await _dose.log(medicineId: medicineId, slot: slot, day: DateTime.now(), status: status);
      if (status == 'taken' || status == 'skipped') {
        await cancelDoseReminders(
          medicineId: medicineId,
          slot: slot,
          doseDate: DateTime.now(),
        );
      }
      await refresh();
      return null;
    } catch (error) {
      _handleError(error);
      _notify();
      await refresh();
      return error is ApiException ? error.message : AppCopy.requestFailed;
    }
  }

  /// Week 9: changes the status of a dose on any day (used by Dose History).
  Future<String?> logDoseFor({
    required int medicineId,
    required String slot,
    required DateTime doseDay,
    required String status,
  }) async {
    try {
      await _dose.log(medicineId: medicineId, slot: slot, day: DateTime.now(), doseDay: doseDay, status: status);
      if (status == 'taken' || status == 'skipped') {
        await cancelDoseReminders(
          medicineId: medicineId,
          slot: slot,
          doseDate: doseDay,
        );
      }
      await refresh();
      return null;
    } catch (error) {
      _handleError(error);
      _notify();
      return error is ApiException ? error.message : AppCopy.requestFailed;
    }
  }

  /// Resets a logged dose back to pending (deletes the log, restores stock).
  Future<String?> resetDoseLog(int doseLogId) async {
    try {
      await _dose.undo(doseLogId, DateTime.now());
      await refresh();
      return null;
    } catch (error) {
      _handleError(error);
      _notify();
      return error is ApiException ? error.message : AppCopy.requestFailed;
    }
  }

  /// Un-marks a dose (for an accidental tap) and restores the stock.
  Future<String?> undoDose(ScheduledDose dose) async {
    final logId = dose.doseLogId;
    if (logId == null) return AppCopy.requestFailed;
    try {
      await _dose.undo(logId, DateTime.now());
      await refresh();
      return null;
    } catch (error) {
      _handleError(error);
      _notify();
      await refresh();
      return error is ApiException ? error.message : AppCopy.requestFailed;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
