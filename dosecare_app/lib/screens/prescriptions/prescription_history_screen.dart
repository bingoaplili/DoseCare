import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/medication_models.dart';
import '../../models/records_models.dart';
import '../../services/api_service.dart';
import '../../services/records_service.dart';
import '../../state/care_controller.dart';
import '../../theme/app_colors.dart';
import '../../utils/app_copy.dart';
import '../../utils/date_labels.dart';
import '../../widgets/app_search_field.dart';
import '../../widgets/async_blocks.dart';
import '../../widgets/empty_state_card.dart';
import '../../widgets/record_card.dart';
import '../../widgets/sheets/prescription_sheets.dart';
import '../../widgets/sub_page.dart';
import 'prescription_detail_screen.dart';
import 'prescription_entry_screen.dart';

Color prescriptionStatusColor(String status) {
  switch (status) {
    case 'active':
      return AppColors.success;
    case 'draft':
      return AppColors.warning;
    default:
      return AppColors.mutedText;
  }
}

String prescriptionStatusLabel(String status) =>
    status.isEmpty ? '' : '${status[0].toUpperCase()}${status.substring(1)}';

/// Week 8A: previously saved prescriptions with search (doctor, medicine,
/// medical field), filters (date, status, field, doctor) and details.
class PrescriptionHistoryScreen extends StatefulWidget {
  final CareController care;
  const PrescriptionHistoryScreen({super.key, required this.care});

  @override
  State<PrescriptionHistoryScreen> createState() => _PrescriptionHistoryScreenState();
}

class _PrescriptionHistoryScreenState extends State<PrescriptionHistoryScreen> {
  final _service = RecordsService();
  final _search = TextEditingController();
  Timer? _debounce;

  PrescriptionFilter _filter = const PrescriptionFilter();
  List<PrescriptionRecord> _items = const [];
  List<FieldRecord> _fields = const [];
  List<DoctorRecord> _doctors = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _loadChoices();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadChoices() async {
    try {
      final results = await Future.wait([_service.fields(), _service.doctors()]);
      if (!mounted) return;
      setState(() {
        _fields = results[0] as List<FieldRecord>;
        _doctors = results[1] as List<DoctorRecord>;
      });
    } on ApiException {
      // Filters simply show fewer choices.
    }
  }

  Future<void> _load() async {
    final requested = _filter;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await _service.prescriptions(requested);
      if (!mounted || !identical(requested, _filter)) return;
      setState(() => _items = items);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = AppCopy.requestFailed);
    } finally {
      if (mounted && identical(requested, _filter)) setState(() => _loading = false);
    }
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      _filter = _filter.copyWith(query: value.trim());
      _load();
    });
  }

  Future<void> _openFilters() async {
    final result = await showPrescriptionFilterSheet(
      context,
      current: _filter,
      fields: _fields,
      doctors: _doctors,
    );
    if (result == null || !mounted) return;
    _filter = result.copyWith(query: _search.text.trim());
    _load();
  }

  void _clear(PrescriptionFilter next) {
    _filter = next.copyWith(query: _search.text.trim());
    _load();
  }

  Future<void> _open(PrescriptionRecord rx) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PrescriptionDetailScreen(care: widget.care, prescriptionId: rx.id)),
    );
    if (mounted) _load();
  }

  Future<void> _add() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PrescriptionEntryScreen(care: widget.care)),
    );
    if (mounted) _load();
  }

  List<Widget> _activeFilterChips() {
    String labelFor<T>(Iterable<T> list, int id, int Function(T) idOf, String Function(T) labelOf) {
      for (final item in list) {
        if (idOf(item) == id) return labelOf(item);
      }
      return 'Selected';
    }

    final chips = <Widget>[];
    Widget chip(String label, VoidCallback onRemove) => InputChip(
          label: Text(label),
          onDeleted: onRemove,
          backgroundColor: AppColors.card,
          side: const BorderSide(color: AppColors.hairline),
          deleteIconColor: AppColors.plum,
        );
    if (_filter.status != null) {
      chips.add(chip(prescriptionStatusLabel(_filter.status!), () => _clear(_filter.copyWith(clearStatus: true))));
    }
    if (_filter.fieldId != null) {
      chips.add(chip(labelFor<FieldRecord>(_fields, _filter.fieldId!, (f) => f.id, (f) => f.name),
          () => _clear(_filter.copyWith(clearField: true))));
    }
    if (_filter.doctorId != null) {
      chips.add(chip(labelFor<DoctorRecord>(_doctors, _filter.doctorId!, (d) => d.id, (d) => d.name),
          () => _clear(_filter.copyWith(clearDoctor: true))));
    }
    if (_filter.from != null) {
      chips.add(chip('From ${DateLabels.shortDate(_filter.from!)}', () => _clear(_filter.copyWith(clearFrom: true))));
    }
    if (_filter.to != null) {
      chips.add(chip('To ${DateLabels.shortDate(_filter.to!)}', () => _clear(_filter.copyWith(clearTo: true))));
    }
    return chips;
  }

  @override
  Widget build(BuildContext context) {
    final chips = _activeFilterChips();
    final filtering = _filter.hasFilters || _filter.query.isNotEmpty;

    return SubPage(
      title: 'Prescription History',
      floatingActionButton: PlumFab(onPressed: _add, tooltip: 'Add prescription'),
      onRefresh: _load,
      children: [
        Row(
          children: [
            Expanded(
              child: AppSearchField(
                controller: _search,
                hint: 'Doctor, medicine or field',
                onChanged: _onSearchChanged,
              ),
            ),
            const SizedBox(width: 10),
            Badge(
              isLabelVisible: _filter.hasFilters,
              backgroundColor: AppColors.cerulean,
              smallSize: 10,
              child: IconButton(
                tooltip: 'Filters',
                onPressed: _openFilters,
                icon: const Icon(Icons.tune_rounded),
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.card,
                  foregroundColor: AppColors.plum,
                  side: const BorderSide(color: AppColors.hairline),
                  fixedSize: const Size(50, 50),
                ),
              ),
            ),
          ],
        ),
        if (chips.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: chips),
        ],
        const SizedBox(height: 16),
        if (_loading && _items.isEmpty)
          const LoadingBlock()
        else if (_error != null && _items.isEmpty)
          ErrorBlock(message: _error!, onRetry: _load)
        else if (_items.isEmpty)
          filtering
              ? const EmptyStateCard(
                  icon: Icons.search_off_rounded,
                  title: 'No prescriptions found',
                  message: 'Try a different search or clear some filters.',
                )
              : EmptyStateCard(
                  icon: Icons.description_outlined,
                  title: 'No prescriptions yet',
                  message: 'Saved prescriptions, their photos and your history are organized here.',
                  actionLabel: 'Add Prescription',
                  onAction: _add,
                )
        else
          for (final rx in _items) ...[
            RecordCard(
              icon: Icons.receipt_long_outlined,
              title: rx.title,
              subtitle: rx.medicines.map((m) => m.name).join(', '),
              extra: [
                if (rx.fieldName != null) rx.fieldName!,
                DateLabels.shortDate(rx.prescriptionDate),
                if (rx.attachmentCount > 0) '${rx.attachmentCount} ${rx.attachmentCount == 1 ? 'photo' : 'photos'}',
              ].join(' • '),
              trailing: StatusChip(label: prescriptionStatusLabel(rx.status), color: prescriptionStatusColor(rx.status)),
              onTap: () => _open(rx),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}
