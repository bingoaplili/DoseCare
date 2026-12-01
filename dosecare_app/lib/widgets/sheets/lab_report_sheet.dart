import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../models/medication_models.dart';
import '../../models/records_models.dart';
import '../../services/api_service.dart';
import '../../services/medication_service.dart';
import '../../services/records_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/attachment_picker.dart';
import '../../utils/toast.dart';
import '../filter_pill.dart';
import 'form_fields.dart';
import 'picker_sheets.dart';
import 'sheet_widgets.dart';

const labReportTypes = ['Blood test', 'Urine test', 'X-ray', 'MRI / CT scan', 'ECG', 'Ultrasound', 'Other'];

/// Add or edit a lab report, optionally attaching a PDF or photo.
/// Returns true when something was saved.
Future<bool?> showLabReportSheet(
  BuildContext context, {
  required RecordsService service,
  required List<FieldRecord> fields,
  LabReportRecord? existing,
  int? presetFieldId,
}) {
  return showDoseCareSheet<bool>(
    context,
    (_) => _LabReportSheet(service: service, fields: fields, existing: existing, presetFieldId: presetFieldId),
  );
}

class _LabReportSheet extends StatefulWidget {
  final RecordsService service;
  final List<FieldRecord> fields;
  final LabReportRecord? existing;
  final int? presetFieldId;

  const _LabReportSheet({
    required this.service,
    required this.fields,
    required this.existing,
    required this.presetFieldId,
  });

  @override
  State<_LabReportSheet> createState() => _LabReportSheetState();
}

class _LabReportSheetState extends State<_LabReportSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _type;
  late final TextEditingController _notes;
  late List<FieldRecord> _fields;
  late DateTime _date;
  int? _fieldId;

  PickedAttachment? _newFile;
  bool _removeFile = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final r = widget.existing;
    _title = TextEditingController(text: r?.title ?? '');
    _type = TextEditingController(text: r?.reportType ?? '');
    _notes = TextEditingController(text: r?.notes ?? '');
    _fields = List.of(widget.fields);
    _date = r?.reportDate ?? DateTime.now();
    _fieldId = r?.fieldId ?? widget.presetFieldId;
  }

  @override
  void dispose() {
    _title.dispose();
    _type.dispose();
    _notes.dispose();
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

  Future<void> _pickFile() async {
    final picked = await pickAttachment(context);
    if (picked != null && mounted) {
      setState(() {
        _newFile = picked;
        _removeFile = false;
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final draft = LabReportDraft(
      title: _title.text,
      reportType: _type.text,
      reportDate: _date,
      fieldId: _fieldId,
      notes: _notes.text,
    );
    final today = DateTime.now();
    LabReportRecord? saved;
    try {
      saved = widget.existing == null
          ? await widget.service.createLabReport(draft, today)
          : await widget.service.updateLabReport(widget.existing!.id, draft, today);
    } on ApiException catch (e) {
      if (mounted) setState(() {
        _error = e.message;
        _saving = false;
      });
      return;
    }

    // The record is saved; now deal with the file. A failure here must not
    // lose the record, so it is reported separately.
    String? fileProblem;
    try {
      final file = _newFile;
      if (file != null) {
        await widget.service.uploadLabReportFile(saved.id, Uint8List.fromList(file.bytes), file.name);
      } else if (_removeFile && widget.existing?.hasFile == true) {
        await widget.service.removeLabReportFile(saved.id);
      }
    } on ApiException catch (e) {
      fileProblem = e.message;
    }

    if (!mounted) return;
    if (fileProblem != null) {
      showToast(context, 'Report saved, but the file was not attached. $fileProblem', error: true);
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    final existingFile = widget.existing?.hasFile == true && !_removeFile && _newFile == null;

    return SheetScaffold(
      title: editing ? 'Edit report' : 'Add a report',
      subtitle: 'Store lab results and medical documents with their date and medical field.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Report title', hint: 'e.g. Full blood count'),
              validator: (v) => requiredText(v, 'Please enter a title for the report.', max: 160),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _type,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Report type (optional)'),
              validator: (v) => optionalText(v, max: 60),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in labReportTypes)
                  FilterPill(
                    label: t,
                    selected: _type.text.trim().toLowerCase() == t.toLowerCase(),
                    onTap: () => setState(() => _type.text = t),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            DateInputField(
              label: 'Report date',
              value: _date,
              lastDate: DateTime.now(),
              onChanged: (d) {
                if (d != null) setState(() => _date = d);
              },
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
              decoration: sheetFieldDecoration('Notes (optional)'),
              validator: (v) => optionalText(v, max: 1000),
            ),
            const SizedBox(height: 14),
            const ChipGroupLabel('File'),
            if (_newFile != null)
              _FileRow(name: _newFile!.name, onRemove: () => setState(() => _newFile = null))
            else if (existingFile)
              _FileRow(
                name: widget.existing!.filename ?? 'Attached file',
                onRemove: () => setState(() => _removeFile = true),
              ),
            if (_newFile == null)
              OutlinedButton.icon(
                onPressed: _saving ? null : _pickFile,
                icon: const Icon(Icons.attach_file_rounded),
                label: Text(existingFile ? 'Replace file' : 'Attach a PDF or photo'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.plum,
                  side: const BorderSide(color: AppColors.hairline),
                  minimumSize: const Size.fromHeight(50),
                  shape: const StadiumBorder(),
                ),
              ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: AppTextStyles.errorText),
            ],
            const SizedBox(height: 20),
            SheetPrimaryButton(
              label: _saving ? 'Saving...' : (editing ? 'Save changes' : 'Save report'),
              onPressed: _saving ? () {} : _save,
            ),
          ],
        ),
      ),
    );
  }
}

class _FileRow extends StatelessWidget {
  final String name;
  final VoidCallback onRemove;
  const _FileRow({required this.name, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: AppColors.fieldFill,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Row(
        children: [
          const Icon(Icons.insert_drive_file_outlined, color: AppColors.cerulean),
          const SizedBox(width: 10),
          Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.interText(size: 14, color: AppColors.inkPlum))),
          IconButton(tooltip: 'Remove file', icon: const Icon(Icons.close_rounded, size: 20), onPressed: onRemove),
        ],
      ),
    );
  }
}
