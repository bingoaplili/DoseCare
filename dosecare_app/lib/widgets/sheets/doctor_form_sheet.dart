import 'package:flutter/material.dart';

import '../../models/medication_models.dart';
import '../../models/records_models.dart';
import '../../services/api_service.dart';
import '../../services/medication_service.dart';
import '../../services/records_service.dart';
import '../../theme/app_text_styles.dart';
import '../filter_pill.dart';
import 'form_fields.dart';
import 'picker_sheets.dart';
import 'sheet_widgets.dart';

/// Add or edit a doctor profile. Returns the saved doctor, or null if cancelled.
Future<DoctorRecord?> showDoctorFormSheet(
  BuildContext context, {
  required RecordsService service,
  required List<FieldRecord> fields,
  DoctorRecord? existing,
}) {
  return showDoseCareSheet<DoctorRecord>(
    context,
    (_) => _DoctorFormSheet(service: service, fields: fields, existing: existing),
  );
}

class _DoctorFormSheet extends StatefulWidget {
  final RecordsService service;
  final List<FieldRecord> fields;
  final DoctorRecord? existing;

  const _DoctorFormSheet({required this.service, required this.fields, required this.existing});

  @override
  State<_DoctorFormSheet> createState() => _DoctorFormSheetState();
}

class _DoctorFormSheetState extends State<_DoctorFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _specialization;
  late final TextEditingController _hospital;
  late final TextEditingController _phone;
  late final TextEditingController _email;
  late final TextEditingController _address;
  late final TextEditingController _notes;
  late List<FieldRecord> _fields;
  int? _fieldId;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final d = widget.existing;
    _name = TextEditingController(text: d?.name ?? '');
    _specialization = TextEditingController(text: d?.specialization ?? '');
    _hospital = TextEditingController(text: d?.hospital ?? '');
    _phone = TextEditingController(text: d?.phone ?? '');
    _email = TextEditingController(text: d?.email ?? '');
    _address = TextEditingController(text: d?.address ?? '');
    _notes = TextEditingController(text: d?.notes ?? '');
    _fields = List.of(widget.fields);
    _fieldId = d?.fieldId;
  }

  @override
  void dispose() {
    for (final c in [_name, _specialization, _hospital, _phone, _email, _address, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _newField() async {
    final created = await showNewFieldDialog(context, MedicationService());
    if (created != null && mounted) {
      setState(() {
        _fields = [..._fields, created];
        _fieldId = created.id;
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final draft = DoctorDraft(
      name: _name.text,
      fieldId: _fieldId,
      specialization: _specialization.text,
      hospital: _hospital.text,
      phone: _phone.text,
      email: _email.text,
      address: _address.text,
      notes: _notes.text,
    );
    try {
      final saved = widget.existing == null
          ? await widget.service.createDoctor(draft)
          : await widget.service.updateDoctor(widget.existing!.id, draft);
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
      title: editing ? 'Edit doctor' : 'Add a doctor',
      subtitle: 'Keep your doctors and their contact details in one place.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Doctor name', hint: 'e.g. Dr. Rahman'),
              validator: (v) => requiredText(v, "Please enter the doctor's name."),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _specialization,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Specialisation', hint: 'e.g. Cardiologist'),
              validator: (v) => optionalText(v, max: 120),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _hospital,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Hospital or clinic'),
              validator: (v) => optionalText(v, max: 160),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Contact number'),
              validator: (v) => optionalText(v, max: 40),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Email (optional)'),
              validator: optionalEmail,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _address,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Address (optional)'),
              validator: (v) => optionalText(v),
            ),
            const SizedBox(height: 14),
            const ChipGroupLabel('Medical field'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in _fields)
                  FilterPill(
                    label: f.name,
                    selected: _fieldId == f.id,
                    onTap: () => setState(() => _fieldId = _fieldId == f.id ? null : f.id),
                  ),
                FilterPill(label: 'New field', icon: Icons.add_rounded, selected: false, onTap: _newField),
              ],
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _notes,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: sheetFieldDecoration('Notes (optional)', hint: 'Clinic days, fees, reminders...'),
              validator: (v) => optionalText(v, max: 1000),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: AppTextStyles.errorText),
            ],
            const SizedBox(height: 20),
            SheetPrimaryButton(
              label: _saving ? 'Saving...' : (editing ? 'Save changes' : 'Save doctor'),
              onPressed: _saving ? () {} : _save,
            ),
          ],
        ),
      ),
    );
  }
}
