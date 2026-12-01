import 'package:flutter/material.dart';

import '../../models/medication_models.dart';
import '../../models/records_models.dart';
import '../../services/api_service.dart';
import '../../services/records_service.dart';
import '../../theme/app_text_styles.dart';
import '../filter_pill.dart';
import 'form_fields.dart';
import 'sheet_widgets.dart';

// ---------------------------------------------------------------------------
// Filter sheet (prescription history)
// ---------------------------------------------------------------------------

/// Returns the new filter, or null if the sheet was dismissed.
Future<PrescriptionFilter?> showPrescriptionFilterSheet(
  BuildContext context, {
  required PrescriptionFilter current,
  required List<FieldRecord> fields,
  required List<DoctorRecord> doctors,
}) {
  return showDoseCareSheet<PrescriptionFilter>(
    context,
    (_) => _FilterSheet(current: current, fields: fields, doctors: doctors),
  );
}

class _FilterSheet extends StatefulWidget {
  final PrescriptionFilter current;
  final List<FieldRecord> fields;
  final List<DoctorRecord> doctors;

  const _FilterSheet({required this.current, required this.fields, required this.doctors});

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late PrescriptionFilter _filter = widget.current;

  static const _statuses = [
    ('active', 'Active'),
    ('draft', 'Draft'),
    ('completed', 'Completed'),
  ];

  @override
  Widget build(BuildContext context) {
    return SheetScaffold(
      title: 'Filter prescriptions',
      subtitle: 'Narrow your history by date, status, field or doctor.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ChipGroupLabel('Status'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilterPill(
                label: 'Any',
                selected: _filter.status == null,
                onTap: () => setState(() => _filter = _filter.copyWith(clearStatus: true)),
              ),
              for (final s in _statuses)
                FilterPill(
                  label: s.$2,
                  selected: _filter.status == s.$1,
                  onTap: () => setState(() => _filter = _filter.copyWith(status: s.$1)),
                ),
            ],
          ),
          if (widget.fields.isNotEmpty) ...[
            const SizedBox(height: 16),
            const ChipGroupLabel('Medical field'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilterPill(
                  label: 'Any',
                  selected: _filter.fieldId == null,
                  onTap: () => setState(() => _filter = _filter.copyWith(clearField: true)),
                ),
                for (final f in widget.fields)
                  FilterPill(
                    label: f.name,
                    selected: _filter.fieldId == f.id,
                    onTap: () => setState(() => _filter = _filter.copyWith(fieldId: f.id)),
                  ),
              ],
            ),
          ],
          if (widget.doctors.isNotEmpty) ...[
            const SizedBox(height: 16),
            DropdownButtonFormField<int?>(
              initialValue: widget.doctors.any((d) => d.id == _filter.doctorId) ? _filter.doctorId : null,
              isExpanded: true,
              decoration: sheetFieldDecoration('Doctor'),
              items: [
                const DropdownMenuItem<int?>(value: null, child: Text('Any doctor')),
                for (final d in widget.doctors) DropdownMenuItem<int?>(value: d.id, child: Text(d.name)),
              ],
              onChanged: (v) => setState(() => _filter = v == null ? _filter.copyWith(clearDoctor: true) : _filter.copyWith(doctorId: v)),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: DateInputField(
                  label: 'From',
                  value: _filter.from,
                  clearable: true,
                  onChanged: (d) => setState(() => _filter = d == null ? _filter.copyWith(clearFrom: true) : _filter.copyWith(from: d)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DateInputField(
                  label: 'To',
                  value: _filter.to,
                  clearable: true,
                  onChanged: (d) => setState(() => _filter = d == null ? _filter.copyWith(clearTo: true) : _filter.copyWith(to: d)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          SheetPrimaryButton(
            label: 'Apply filters',
            onPressed: () {
              final from = _filter.from;
              final to = _filter.to;
              if (from != null && to != null && from.isAfter(to)) {
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(const SnackBar(content: Text('The "From" date must be before the "To" date.')));
                return;
              }
              Navigator.of(context).pop(_filter);
            },
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).pop(PrescriptionFilter(query: widget.current.query)),
              child: const Text('Clear all filters'),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Edit sheet (prescription record details)
// ---------------------------------------------------------------------------

/// Edit who prescribed it, the medical field, date and notes. Medicines and
/// schedules are not edited here (that would change doses and stock).
Future<bool?> showPrescriptionEditSheet(
  BuildContext context, {
  required RecordsService service,
  required PrescriptionRecord prescription,
  required List<DoctorRecord> doctors,
  required List<FieldRecord> fields,
}) {
  return showDoseCareSheet<bool>(
    context,
    (_) => _EditSheet(service: service, prescription: prescription, doctors: doctors, fields: fields),
  );
}

class _EditSheet extends StatefulWidget {
  final RecordsService service;
  final PrescriptionRecord prescription;
  final List<DoctorRecord> doctors;
  final List<FieldRecord> fields;

  const _EditSheet({
    required this.service,
    required this.prescription,
    required this.doctors,
    required this.fields,
  });

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late final TextEditingController _notes;
  late DateTime _date;
  int? _doctorId;
  int? _fieldId;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = widget.prescription;
    _notes = TextEditingController(text: p.notes ?? '');
    _date = p.prescriptionDate;
    _doctorId = widget.doctors.any((d) => d.id == p.doctorId) ? p.doctorId : null;
    _fieldId = widget.fields.any((f) => f.id == p.fieldId) ? p.fieldId : null;
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_notes.text.trim().length > 500) {
      setState(() => _error = 'Please keep the notes under 500 characters.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.updatePrescription(
        widget.prescription.id,
        doctorId: _doctorId,
        fieldId: _fieldId,
        date: _date,
        notes: _notes.text,
        today: DateTime.now(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SheetScaffold(
      title: 'Edit prescription',
      subtitle: 'Update the doctor, field, date or notes. Medicines and schedules stay as they are.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownButtonFormField<int?>(
            initialValue: _doctorId,
            isExpanded: true,
            decoration: sheetFieldDecoration('Doctor'),
            items: [
              const DropdownMenuItem<int?>(value: null, child: Text('No doctor')),
              for (final d in widget.doctors) DropdownMenuItem<int?>(value: d.id, child: Text(d.name)),
            ],
            onChanged: (v) => setState(() => _doctorId = v),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            initialValue: _fieldId,
            isExpanded: true,
            decoration: sheetFieldDecoration('Medical field'),
            items: [
              const DropdownMenuItem<int?>(value: null, child: Text('No field')),
              for (final f in widget.fields) DropdownMenuItem<int?>(value: f.id, child: Text(f.name)),
            ],
            onChanged: (v) => setState(() => _fieldId = v),
          ),
          const SizedBox(height: 12),
          DateInputField(
            label: 'Prescription date',
            value: _date,
            lastDate: DateTime.now(),
            onChanged: (d) {
              if (d != null) setState(() => _date = d);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notes,
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: sheetFieldDecoration('Notes (optional)'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: AppTextStyles.errorText),
          ],
          const SizedBox(height: 20),
          SheetPrimaryButton(label: _saving ? 'Saving...' : 'Save changes', onPressed: _saving ? () {} : _save),
        ],
      ),
    );
  }
}
