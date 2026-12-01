import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/medication_models.dart';
import '../../models/records_models.dart';
import '../../services/api_service.dart';
import '../../services/records_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/app_copy.dart';
import '../../utils/date_labels.dart';
import '../../widgets/app_search_field.dart';
import '../../widgets/async_blocks.dart';
import '../../widgets/empty_state_card.dart';
import '../../widgets/filter_pill.dart';
import '../../widgets/record_card.dart';
import '../../widgets/sheets/lab_report_sheet.dart';
import '../../widgets/sub_page.dart';
import 'lab_report_detail_screen.dart';

IconData labReportIcon(LabReportRecord r) {
  if (!r.hasFile) return Icons.science_outlined;
  return r.isPdf ? Icons.picture_as_pdf_outlined : Icons.image_outlined;
}

enum _Grouping { date, field }

/// Week 9A: lab reports and medical documents, organised by date or medical
/// field, searchable and filterable.
class LabReportsScreen extends StatefulWidget {
  const LabReportsScreen({super.key});

  @override
  State<LabReportsScreen> createState() => _LabReportsScreenState();
}

class _LabReportsScreenState extends State<LabReportsScreen> {
  final _service = RecordsService();
  final _search = TextEditingController();
  Timer? _debounce;

  List<LabReportRecord> _reports = const [];
  List<FieldRecord> _fields = const [];
  final Set<String> _knownTypes = {};
  bool _loading = true;
  String? _error;

  String _query = '';
  int? _fieldId;
  String? _type;
  DateTimeRange? _range;
  _Grouping _grouping = _Grouping.date;

  @override
  void initState() {
    super.initState();
    _load();
    _loadFields();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadFields() async {
    try {
      final fields = await _service.fields();
      if (mounted) setState(() => _fields = fields);
    } on ApiException {
      // Field chips are optional.
    }
  }

  bool get _filtering => _query.isNotEmpty || _fieldId != null || _type != null || _range != null;

  Future<void> _load() async {
    final token = '$_query|$_fieldId|$_type|${_range?.start}|${_range?.end}';
    _lastToken = token;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final reports = await _service.labReports(
        query: _query,
        fieldId: _fieldId,
        reportType: _type,
        from: _range?.start,
        to: _range?.end,
      );
      if (!mounted || token != _lastToken) return;
      setState(() {
        _reports = reports;
        for (final r in reports) {
          if (r.reportType != null && r.reportType!.isNotEmpty) _knownTypes.add(r.reportType!);
        }
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = AppCopy.requestFailed);
    } finally {
      if (mounted && token == _lastToken) setState(() => _loading = false);
    }
  }

  String _lastToken = '';

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      _query = value.trim();
      _load();
    });
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: _range,
    );
    if (picked != null && mounted) {
      _range = picked;
      _load();
    }
  }

  Future<void> _add() async {
    await _loadFields();
    if (!mounted) return;
    final saved = await showLabReportSheet(context, service: _service, fields: _fields, presetFieldId: _fieldId);
    if (saved == true) _load();
  }

  Future<void> _open(LabReportRecord r) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LabReportDetailScreen(reportId: r.id)));
    if (mounted) _load();
  }

  /// Groups the (already date-sorted) reports under month or field headings.
  Map<String, List<LabReportRecord>> _grouped() {
    final groups = <String, List<LabReportRecord>>{};
    for (final r in _reports) {
      final key = _grouping == _Grouping.date
          ? DateLabels.monthYear(r.reportDate)
          : (r.fieldName ?? 'No medical field');
      groups.putIfAbsent(key, () => []).add(r);
    }
    if (_grouping == _Grouping.field) {
      final keys = groups.keys.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      return {for (final k in keys) k: groups[k]!};
    }
    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final types = _knownTypes.toList()..sort();
    final groups = _grouped();

    return SubPage(
      title: 'Lab Reports',
      floatingActionButton: PlumFab(onPressed: _add, tooltip: 'Add report'),
      onRefresh: _load,
      children: [
        AppSearchField(controller: _search, hint: 'Search title, type or notes', onChanged: _onSearchChanged),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const ClampingScrollPhysics(),
          child: Row(
            children: [
              FilterPill(
                label: 'By date',
                icon: Icons.calendar_month_outlined,
                selected: _grouping == _Grouping.date,
                onTap: () => setState(() => _grouping = _Grouping.date),
              ),
              const SizedBox(width: 8),
              FilterPill(
                label: 'By field',
                icon: Icons.folder_open_rounded,
                selected: _grouping == _Grouping.field,
                onTap: () => setState(() => _grouping = _Grouping.field),
              ),
              const SizedBox(width: 8),
              FilterPill(
                label: _range == null
                    ? 'Date range'
                    : '${DateLabels.shortDate(_range!.start)} – ${DateLabels.shortDate(_range!.end)}',
                icon: Icons.date_range_rounded,
                selected: _range != null,
                onTap: _range == null
                    ? _pickRange
                    : () {
                        _range = null;
                        _load();
                      },
              ),
            ],
          ),
        ),
        if (_fields.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in _fields)
                FilterPill(
                  label: f.name,
                  selected: _fieldId == f.id,
                  onTap: () {
                    _fieldId = _fieldId == f.id ? null : f.id;
                    _load();
                  },
                ),
            ],
          ),
        ],
        if (types.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in types)
                FilterPill(
                  label: t,
                  selected: _type == t,
                  onTap: () {
                    _type = _type == t ? null : t;
                    _load();
                  },
                ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        if (_loading && _reports.isEmpty)
          const LoadingBlock()
        else if (_error != null && _reports.isEmpty)
          ErrorBlock(message: _error!, onRetry: _load)
        else if (_reports.isEmpty)
          _filtering
              ? const EmptyStateCard(
                  icon: Icons.search_off_rounded,
                  title: 'No reports found',
                  message: 'Try a different search or clear a filter.',
                )
              : EmptyStateCard(
                  icon: Icons.science_outlined,
                  title: 'No reports yet',
                  message: 'Lab reports and documents are stored here by date and medical field.',
                  actionLabel: 'Add a report',
                  onAction: _add,
                )
        else
          for (final entry in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 10, top: 6),
              child: Text(
                entry.key.toUpperCase(),
                style: AppTextStyles.jakarta(size: 11, weight: FontWeight.w700, color: AppColors.olive, letterSpacing: 0.9),
              ),
            ),
            for (final r in entry.value) ...[
              RecordCard(
                icon: labReportIcon(r),
                title: r.title,
                subtitle: r.subtitle,
                extra: r.hasFile ? '${r.isPdf ? 'PDF' : 'Image'} • ${formatFileSize(r.sizeBytes)}' : 'No file attached',
                trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.mutedText),
                onTap: () => _open(r),
              ),
              const SizedBox(height: 10),
            ],
          ],
      ],
    );
  }
}
