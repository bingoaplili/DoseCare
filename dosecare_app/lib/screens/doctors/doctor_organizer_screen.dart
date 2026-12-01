import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/medication_models.dart';
import '../../services/api_service.dart';
import '../../services/records_service.dart';
import '../../state/care_controller.dart';
import '../../theme/app_colors.dart';
import '../../utils/app_copy.dart';
import '../../widgets/app_search_field.dart';
import '../../widgets/async_blocks.dart';
import '../../widgets/empty_state_card.dart';
import '../../widgets/record_card.dart';
import '../../widgets/sheets/doctor_form_sheet.dart';
import '../../widgets/sub_page.dart';
import 'doctor_detail_screen.dart';

/// Week 8B: all of the user's doctors, searchable by name or specialisation.
class DoctorOrganizerScreen extends StatefulWidget {
  final CareController care;
  const DoctorOrganizerScreen({super.key, required this.care});

  @override
  State<DoctorOrganizerScreen> createState() => _DoctorOrganizerScreenState();
}

class _DoctorOrganizerScreenState extends State<DoctorOrganizerScreen> {
  final _service = RecordsService();
  final _search = TextEditingController();
  Timer? _debounce;

  List<DoctorRecord> _doctors = const [];
  List<FieldRecord> _fields = const [];
  bool _loading = true;
  String? _error;
  String _query = '';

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
      // Only used for the form; the list still works.
    }
  }

  Future<void> _load() async {
    final requested = _query;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final doctors = await _service.doctors(query: requested);
      if (!mounted || requested != _query) return;
      setState(() => _doctors = doctors);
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

  Future<void> _add() async {
    await _loadFields();
    if (!mounted) return;
    final saved = await showDoctorFormSheet(context, service: _service, fields: _fields);
    if (saved != null) _load();
  }

  Future<void> _open(DoctorRecord doctor) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => DoctorDetailScreen(care: widget.care, doctorId: doctor.id)),
    );
    if (mounted) {
      _load();
      widget.care.refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    return SubPage(
      title: 'Doctors',
      floatingActionButton: PlumFab(onPressed: _add, tooltip: 'Add doctor'),
      onRefresh: _load,
      children: [
        AppSearchField(controller: _search, hint: 'Search by name or specialisation', onChanged: _onSearchChanged),
        const SizedBox(height: 16),
        if (_loading && _doctors.isEmpty)
          const LoadingBlock()
        else if (_error != null && _doctors.isEmpty)
          ErrorBlock(message: _error!, onRetry: _load)
        else if (_doctors.isEmpty)
          _query.isNotEmpty
              ? EmptyStateCard(
                  icon: Icons.search_off_rounded,
                  title: 'No doctors match "$_query"',
                  message: 'Try a different name or specialisation.',
                )
              : EmptyStateCard(
                  icon: Icons.medical_services_outlined,
                  title: 'No doctors yet',
                  message: 'Add your doctors to keep their details, visits and prescriptions together.',
                  actionLabel: 'Add a doctor',
                  onAction: _add,
                )
        else
          for (final d in _doctors) ...[
            RecordCard(
              icon: Icons.medical_services_outlined,
              title: d.name,
              subtitle: d.subtitle,
              extra: _counts(d),
              trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.mutedText),
              onTap: () => _open(d),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  String _counts(DoctorRecord d) {
    final visits = d.appointmentCount == 1 ? '1 visit' : '${d.appointmentCount} visits';
    final rx = d.prescriptionCount == 1 ? '1 prescription' : '${d.prescriptionCount} prescriptions';
    return '$visits • $rx';
  }
}
