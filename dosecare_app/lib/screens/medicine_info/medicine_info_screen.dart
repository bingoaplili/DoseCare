import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/medication_models.dart';
import '../../models/records_models.dart';
import '../../services/api_service.dart';
import '../../services/records_service.dart';
import '../../state/care_controller.dart';
import '../../theme/app_colors.dart';
import '../../utils/app_copy.dart';
import '../../widgets/app_search_field.dart';
import '../../widgets/async_blocks.dart';
import '../../widgets/empty_state_card.dart';
import '../../widgets/filter_pill.dart';
import '../../widgets/record_card.dart';
import '../../widgets/sheets/medicine_info_sheet.dart';
import '../../widgets/sub_page.dart';
import 'medicine_info_detail_screen.dart';

/// Week 7: search the medicine library, see details, add / edit / delete.
/// While searching it also lists matching medicines from the user's
/// prescriptions, which can be saved to the library with one tap.
class MedicineInfoScreen extends StatefulWidget {
  final CareController care;
  const MedicineInfoScreen({super.key, required this.care});

  @override
  State<MedicineInfoScreen> createState() => _MedicineInfoScreenState();
}

class _MedicineInfoScreenState extends State<MedicineInfoScreen> {
  final _service = RecordsService();
  final _search = TextEditingController();
  Timer? _debounce;

  List<MedicineInfoRecord> _items = const [];
  List<DoctorRecord> _doctors = const [];
  bool _loading = true;
  String? _error;
  String _query = '';
  String? _category;

  @override
  void initState() {
    super.initState();
    _load();
    _loadDoctors();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadDoctors() async {
    try {
      final doctors = await _service.doctors();
      if (mounted) setState(() => _doctors = doctors);
    } on ApiException {
      // The doctor list is only needed for linking; the screen works without it.
    }
  }

  Future<void> _load() async {
    final requested = _query;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await _service.medicineInfos(query: requested);
      if (!mounted || requested != _query) return; // a newer search is running
      setState(() => _items = items);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = AppCopy.requestFailed);
    } finally {
      if (mounted && requested == _query) setState(() => _loading = false);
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

  Future<void> _add({String prefillName = ''}) async {
    final saved = await showMedicineInfoSheet(
      context,
      service: _service,
      doctors: _doctors,
      prescriptions: widget.care.prescriptions,
      prefillName: prefillName,
      suggestions: widget.care.knownMedicineNames,
    );
    if (saved != null) _load();
  }

  Future<void> _open(MedicineInfoRecord item) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MedicineInfoDetailScreen(care: widget.care, infoId: item.id, doctors: _doctors),
      ),
    );
    if (mounted) _load();
  }

  /// Medicines from the user's prescriptions that match the search but are
  /// not in the library yet.
  List<MedicineRecord> get _prescriptionMatches {
    if (_query.isEmpty) return const [];
    final needle = _query.toLowerCase();
    final inLibrary = _items.map((i) => i.name.toLowerCase()).toSet();
    final seen = <String>{};
    final result = <MedicineRecord>[];
    for (final rx in widget.care.prescriptions) {
      for (final m in rx.medicines) {
        final key = m.name.toLowerCase();
        if (key.contains(needle) && !inLibrary.contains(key) && seen.add(key)) result.add(m);
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final categories = <String>{
      for (final i in _items)
        if (i.category != null && i.category!.isNotEmpty) i.category!,
    }.toList()
      ..sort();
    final shown = _category == null ? _items : _items.where((i) => i.category == _category).toList();
    final fromPrescriptions = _prescriptionMatches;

    return SubPage(
      title: 'Medicine Info',
      floatingActionButton: PlumFab(onPressed: _add, tooltip: 'Add medicine info'),
      onRefresh: _load,
      children: [
        AppSearchField(controller: _search, hint: 'Search by medicine name', onChanged: _onSearchChanged),
        if (categories.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilterPill(label: 'All', selected: _category == null, onTap: () => setState(() => _category = null)),
              for (final c in categories)
                FilterPill(
                  label: c,
                  selected: _category == c,
                  onTap: () => setState(() => _category = _category == c ? null : c),
                ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        if (_loading && _items.isEmpty)
          const LoadingBlock()
        else if (_error != null && _items.isEmpty)
          ErrorBlock(message: _error!, onRetry: _load)
        else ...[
          if (shown.isEmpty && fromPrescriptions.isEmpty) _empty(),
          for (final item in shown) ...[
            RecordCard(
              icon: item.form.icon,
              title: item.name,
              subtitle: item.subtitle,
              extra: item.doctorName == null ? null : 'Prescribed by ${item.doctorName}',
              trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.mutedText),
              onTap: () => _open(item),
            ),
            const SizedBox(height: 10),
          ],
          if (fromPrescriptions.isNotEmpty) ...[
            const SectionTitle('In your prescriptions'),
            for (final m in fromPrescriptions) ...[
              RecordCard(
                icon: m.form.icon,
                title: m.name,
                subtitle: '${m.detailLine} • ${m.doseLabel}',
                extra: 'Not in your library yet',
                trailing: IconButton(
                  tooltip: 'Save to library',
                  icon: const Icon(Icons.bookmark_add_outlined, color: AppColors.plum),
                  onPressed: () => _add(prefillName: m.name),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ],
      ],
    );
  }

  Widget _empty() {
    if (_query.isNotEmpty || _category != null) {
      return EmptyStateCard(
        icon: Icons.search_off_rounded,
        title: _query.isNotEmpty ? 'No medicines match "$_query"' : 'No medicines in this category',
        message: 'Check the spelling, or add this medicine to your library.',
        actionLabel: 'Add medicine info',
        onAction: () => _add(prefillName: _query),
      );
    }
    return EmptyStateCard(
      icon: Icons.menu_book_outlined,
      title: 'Your medicine library is empty',
      message: 'Save the dosage, form, category and notes for the medicines you use, so they are easy to find.',
      actionLabel: 'Add medicine info',
      onAction: _add,
    );
  }
}
