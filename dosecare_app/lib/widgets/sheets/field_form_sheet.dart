import 'package:flutter/material.dart';

import '../../services/api_service.dart';
import '../../services/records_service.dart';
import '../../theme/app_text_styles.dart';
import '../filter_pill.dart';
import 'form_fields.dart';
import 'sheet_widgets.dart';

const commonFields = ['General Medicine', 'Cardiology', 'Dermatology', 'Neurology', 'Endocrinology', 'Orthopedics'];

/// Create or rename a medical field folder. Returns true when saved.
Future<bool?> showFieldFormSheet(
  BuildContext context, {
  required RecordsService service,
  int? fieldId,
  String initialName = '',
  String initialDescription = '',
}) {
  return showDoseCareSheet<bool>(
    context,
    (_) => _FieldFormSheet(
      service: service,
      fieldId: fieldId,
      initialName: initialName,
      initialDescription: initialDescription,
    ),
  );
}

class _FieldFormSheet extends StatefulWidget {
  final RecordsService service;
  final int? fieldId;
  final String initialName;
  final String initialDescription;

  const _FieldFormSheet({
    required this.service,
    required this.fieldId,
    required this.initialName,
    required this.initialDescription,
  });

  @override
  State<_FieldFormSheet> createState() => _FieldFormSheetState();
}

class _FieldFormSheetState extends State<_FieldFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(text: widget.initialName);
  late final TextEditingController _description = TextEditingController(text: widget.initialDescription);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (widget.fieldId == null) {
        await widget.service.createField(_name.text, _description.text);
      } else {
        await widget.service.updateField(widget.fieldId!, _name.text, _description.text);
      }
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
    final editing = widget.fieldId != null;
    return SheetScaffold(
      title: editing ? 'Edit medical field' : 'New medical field',
      subtitle: 'A folder that groups your doctors, prescriptions, reports and medicines.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Field name', hint: 'e.g. Cardiology'),
              validator: (v) => requiredText(v, 'Please enter a name.', max: 80),
            ),
            if (!editing) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final f in commonFields)
                    FilterPill(
                      label: f,
                      selected: _name.text.trim().toLowerCase() == f.toLowerCase(),
                      onTap: () => setState(() => _name.text = f),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            TextFormField(
              controller: _description,
              minLines: 1,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: sheetFieldDecoration('Description (optional)'),
              validator: (v) => optionalText(v),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: AppTextStyles.errorText),
            ],
            const SizedBox(height: 20),
            SheetPrimaryButton(
              label: _saving ? 'Saving...' : (editing ? 'Save changes' : 'Create folder'),
              onPressed: _saving ? () {} : _save,
            ),
          ],
        ),
      ),
    );
  }
}
