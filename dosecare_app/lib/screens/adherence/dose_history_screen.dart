import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/adherence_models.dart';
import '../../services/adherence_service.dart';
import '../../services/api_service.dart';
import '../../state/care_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/app_copy.dart';
import '../../utils/date_labels.dart';
import '../../utils/toast.dart';
import '../../widgets/app_search_field.dart';
import '../../widgets/async_blocks.dart';
import '../../widgets/empty_state_card.dart';
import '../../widgets/filter_pill.dart';
import '../../widgets/record_card.dart';
import '../../widgets/sub_page.dart';

Color doseLogColor(DoseLogStatus status) {
  switch (status) {
    case DoseLogStatus.taken:
      return AppColors.success;
    case DoseLogStatus.skipped:
      return AppColors.warning;
    case DoseLogStatus.missed:
      return AppColors.error;
  }
}

IconData doseLogIcon(DoseLogStatus status) {
  switch (status) {
    case DoseLogStatus.taken:
      return Icons.check_circle_outline_rounded;
    case DoseLogStatus.skipped:
      return Icons.skip_next_rounded;
    case DoseLogStatus.missed:
      return Icons.event_busy_outlined;
  }
}

/// Week 9B: the complete dose activity log. Every dose that was taken,
/// skipped or missed, with its scheduled time and when the user acted.
/// Past doses with no action recorded are shown as missed.
class DoseHistoryScreen extends StatefulWidget {
  final CareController care;
  const DoseHistoryScreen({super.key, required this.care});

  @override
  State<DoseHistoryScreen> createState() => _DoseHistoryScreenState();
}

class _DoseHistoryScreenState extends State<DoseHistoryScreen> {
  final _service = AdherenceService();
  final _search = TextEditingController();
  Timer? _debounce;

  List<DoseHistoryRecord> _items = const [];
  bool _loading = true;
  String? _error;
  int _requestId = 0;

  DoseLogStatus? _status;
  int _days = 30;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final id = ++_requestId;
    final today = DateTime.now();
    setState(() {
      _loading = _items.isEmpty;
      _error = null;
    });
    try {
      final items = await _service.history(
        day: today,
        start: DateTime(today.year, today.month, today.day).subtract(Duration(days: _days - 1)),
        end: today,
        status: _status,
        query: _query,
      );
      if (mounted && id == _requestId) setState(() => _items = items);
    } on ApiException catch (e) {
      if (mounted && id == _requestId) setState(() => _error = e.message);
    } catch (_) {
      if (mounted && id == _requestId) setState(() => _error = AppCopy.requestFailed);
    } finally {
      if (mounted && id == _requestId) setState(() => _loading = false);
    }
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      _query = value.trim();
      _load();
    });
  }

  Future<void> _setStatus(DoseHistoryRecord r, DoseLogStatus status) async {
    final error = await widget.care.logDoseFor(
      medicineId: r.medicineId,
      slot: r.slot.api,
      doseDay: r.doseDate,
      status: status.api,
    );
    if (!mounted) return;
    if (error != null) {
      showToast(context, error, error: true);
    } else {
      showToast(context, 'Dose marked as ${status.label.toLowerCase()}.');
    }
    _load();
  }

  Future<void> _reset(DoseHistoryRecord r) async {
    final id = r.doseLogId;
    if (id == null) return;
    final error = await widget.care.resetDoseLog(id);
    if (!mounted) return;
    if (error != null) {
      showToast(context, error, error: true);
    } else {
      showToast(context, 'Dose reset. Any stock deducted was restored.');
    }
    _load();
  }

  String _actedLabel(DoseHistoryRecord r) {
    if (!r.logged) return 'No action recorded';
    final at = r.actedAt;
    if (at == null) return '';
    final sameDay = at.year == r.doseDate.year && at.month == r.doseDate.month && at.day == r.doseDate.day;
    final time = DateLabels.clock12(at.hour, at.minute);
    return sameDay ? '${r.status.label} at $time' : '${r.status.label} on ${DateLabels.shortDate(at)}, $time';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final groups = <DateTime, List<DoseHistoryRecord>>{};
    for (final r in _items) {
      groups.putIfAbsent(r.doseDate, () => []).add(r);
    }

    return SubPage(
      title: 'Dose History',
      onRefresh: _load,
      children: [
        AppSearchField(controller: _search, hint: 'Search by medicine', onChanged: _onSearchChanged),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const ClampingScrollPhysics(),
          child: Row(
            children: [
              FilterPill(label: 'All', selected: _status == null, onTap: () {
                _status = null;
                _load();
              }),
              for (final s in DoseLogStatus.values) ...[
                const SizedBox(width: 8),
                FilterPill(
                  label: s.label,
                  selected: _status == s,
                  onTap: () {
                    _status = _status == s ? null : s;
                    _load();
                  },
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final d in const [7, 30, 90]) ...[
              FilterPill(
                label: 'Last $d days',
                selected: _days == d,
                onTap: () {
                  _days = d;
                  _load();
                },
              ),
              const SizedBox(width: 8),
            ],
          ],
        ),
        const SizedBox(height: 16),
        if (_loading && _items.isEmpty)
          const LoadingBlock()
        else if (_error != null && _items.isEmpty)
          ErrorBlock(message: _error!, onRetry: _load)
        else if (_items.isEmpty)
          EmptyStateCard(
            icon: Icons.history_rounded,
            title: _status == null && _query.isEmpty ? 'No dose activity yet' : 'No doses found',
            message: _status == null && _query.isEmpty
                ? 'Doses you take, skip or miss appear here, with the time you acted.'
                : 'Try a different filter or a longer time range.',
          )
        else
          for (final entry in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 10, top: 6),
              child: Text(
                DateLabels.dayHeading(entry.key, now).toUpperCase(),
                style: AppTextStyles.jakarta(size: 11, weight: FontWeight.w700, color: AppColors.olive, letterSpacing: 0.9),
              ),
            ),
            for (final r in entry.value) ...[
              RecordCard(
                icon: doseLogIcon(r.status),
                title: r.medicineName,
                subtitle: '${r.slot.label} • scheduled ${r.scheduledLabel}',
                extra: _actedLabel(r),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    StatusChip(label: r.status.label, color: doseLogColor(r.status)),
                    PopupMenuButton<String>(
                      tooltip: 'Change status',
                      color: AppColors.card,
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.more_vert_rounded, color: AppColors.mutedText),
                      onSelected: (v) {
                        if (v == 'reset') {
                          _reset(r);
                        } else {
                          _setStatus(r, DoseLogStatus.fromApi(v));
                        }
                      },
                      itemBuilder: (_) => [
                        for (final s in DoseLogStatus.values)
                          if (s != r.status || !r.logged) PopupMenuItem(value: s.api, child: Text('Mark as ${s.label.toLowerCase()}')),
                        if (r.logged && r.doseLogId != null) const PopupMenuItem(value: 'reset', child: Text('Reset to pending')),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
      ],
    );
  }
}
