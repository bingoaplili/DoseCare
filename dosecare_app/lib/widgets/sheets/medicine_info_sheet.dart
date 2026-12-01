import 'package:flutter/material.dart';

import '../../models/care_models.dart' show MedicineForm;
import '../../models/medication_models.dart';
import '../../models/records_models.dart';
import '../../services/api_service.dart';
import '../../services/records_service.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_labels.dart';
import '../filter_pill.dart';
import 'form_fields.dart';
import 'sheet_widgets.dart';

const _categories = [
  'Pain relief',
  'Antibiotic',
  'Blood pressure',
  'Diabetes',
  'Allergy',
  'Digestive',
  'Vitamin',
  'Heart',
];

/// Add or edit a medicine library entry. Returns the saved record, or null
/// if the user cancelled.
Future<MedicineInfoRecord?> showMedicineInfoSheet(
  BuildContext context, {
  required RecordsService service,
  required List<DoctorRecord> doctors,
  required List<PrescriptionRecord> prescriptions,
  MedicineInfoRecord? existing,
  String prefillName = '',
  List<String> suggestions = const [],
}) {
  return showDoseCareSheet<MedicineInfoRecord>(
    context,
    (_) => _MedicineInfoSheet(
      service: service,
      doctors: doctors,
      prescriptions: prescriptions,
      existing: existing,
      prefillName: prefillName,
      suggestions: suggestions,
    ),
  );
}

class _MedicineInfoSheet extends StatefulWidget {
  final RecordsService service;
  final List<DoctorRecord> doctors;
  final List<PrescriptionRecord> prescriptions;
  final MedicineInfoRecord? existing;
  final String prefillName;
  final List<String> suggestions;

  const _MedicineInfoSheet({
    required this.service,
    required this.doctors,
    required this.prescriptions,
    required this.existing,
    required this.prefillName,
    required this.suggestions,
  });

  @override
  State<_MedicineInfoSheet> createState() => _MedicineInfoSheetState();
}

class _MedicineInfoSheetState extends State<_MedicineInfoSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _dosage;
  late final TextEditingController _category;
  late final TextEditingController _notes;
  late MedicineForm _form;
  int? _doctorId;
  int? _prescriptionId;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.name ?? widget.prefillName);
    _dosage = TextEditingController(text: e?.dosage ?? '');
    _category = TextEditingController(text: e?.category ?? '');
    _notes = TextEditingController(text: e?.notes ?? '');
    _form = e?.form ?? MedicineForm.tablet;
    _doctorId = widget.doctors.any((d) => d.id == e?.doctorId) ? e?.doctorId : null;
    _prescriptionId = widget.prescriptions.any((p) => p.id == e?.prescriptionId) ? e?.prescriptionId : null;
  }

  @override
  void dispose() {
    _name.dispose();
    _dosage.dispose();
    _category.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final draft = MedicineInfoDraft(
      name: _name.text,
      dosage: _dosage.text,
      form: _form,
      category: _category.text,
      notes: _notes.text,
      doctorId: _doctorId,
      prescriptionId: _prescriptionId,
    );
    try {
      final saved = widget.existing == null
          ? await widget.service.createMedicineInfo(draft)
          : await widget.service.updateMedicineInfo(widget.existing!.id, draft);
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return SheetScaffold(
      title: editing ? 'Edit medicine info' : 'Add medicine info',
      subtitle: 'Keep dosage, form, category and notes for a medicine in one place.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!editing && widget.suggestions.isNotEmpty) ...[
              const ChipGroupLabel('From your prescriptions'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final name in widget.suggestions.take(6))
                    FilterPill(
                      label: name,
                      selected: _name.text.trim().toLowerCase() == name.toLowerCase(),
                      onTap: () => setState(() => _name.text = name),
                    ),
                ],
              ),
              const SizedBox(height: 14),
            ],
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Medicine name', hint: 'e.g. Metformin'),
              validator: (v) => requiredText(v, 'Please enter the medicine name.'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _dosage,
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Dosage (optional)', hint: 'e.g. 500 mg, once a day'),
              validator: (v) => optionalText(v, max: 80),
            ),
            const SizedBox(height: 14),
            const ChipGroupLabel('Form'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in MedicineForm.values)
                  FilterPill(label: f.label, icon: f.icon, selected: _form == f, onTap: () => setState(() => _form = f)),
              ],
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _category,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Category (optional)', hint: 'e.g. Antibiotic'),
              validator: (v) => optionalText(v, max: 60),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in _categories)
                  FilterPill(
                    label: c,
                    selected: _category.text.trim().toLowerCase() == c.toLowerCase(),
                    onTap: () => setState(() => _category.text = c),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _notes,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: sheetFieldDecoration('Notes (optional)', hint: 'Side effects, how it helps, reminders...'),
              validator: (v) => optionalText(v, max: 1000),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<int?>(
              initialValue: _doctorId,
              isExpanded: true,
              decoration: sheetFieldDecoration('Prescribed by (optional)'),
              items: [
                const DropdownMenuItem<int?>(value: null, child: Text('No doctor')),
                for (final d in widget.doctors) DropdownMenuItem<int?>(value: d.id, child: Text(d.name)),
              ],
              onChanged: (v) => setState(() => _doctorId = v),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int?>(
              initialValue: _prescriptionId,
              isExpanded: true,
              decoration: sheetFieldDecoration('Linked prescription (optional)'),
              items: [
                const DropdownMenuItem<int?>(value: null, child: Text('No prescription')),
                for (final p in widget.prescriptions)
                  DropdownMenuItem<int?>(
                    value: p.id,
                    child: Text('${p.title} • ${DateLabels.shortDate(p.prescriptionDate)}', overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() => _prescriptionId = v),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: AppTextStyles.errorText),
            ],
            const SizedBox(height: 20),
            SheetPrimaryButton(
              label: _saving ? 'Saving...' : (editing ? 'Save changes' : 'Add to library'),
              onPressed: _saving ? () {} : _save,
            ),
            const SizedBox(height: 12),
            const SheetNote(text: 'Medicine info is a reference for you. It does not create reminders; use Add Prescription for that.'),
          ],
        ),
      ),
    );
  }
}
