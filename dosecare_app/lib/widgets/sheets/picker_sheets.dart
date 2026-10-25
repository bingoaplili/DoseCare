import 'package:flutter/material.dart';

import '../../models/medication_models.dart';
import '../../services/api_service.dart';
import '../../services/medication_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../filter_pill.dart';
import 'sheet_widgets.dart';

/// Result of the doctor picker. [doctor] is null when the user chose
/// "No doctor".
class DoctorPick {
  final DoctorRecord? doctor;
  const DoctorPick(this.doctor);
}

Future<DoctorPick?> showDoctorPicker(
  BuildContext context, {
  required List<DoctorRecord> doctors,
  required List<FieldRecord> fields,
  required int? selectedId,
  required MedicationService service,
}) {
  return showDoseCareSheet<DoctorPick>(
    context,
    (_) => _DoctorPicker(
      doctors: doctors,
      fields: fields,
      selectedId: selectedId,
      service: service,
    ),
  );
}

class _DoctorPicker extends StatefulWidget {
  final List<DoctorRecord> doctors;
  final List<FieldRecord> fields;
  final int? selectedId;
  final MedicationService service;

  const _DoctorPicker({
    required this.doctors,
    required this.fields,
    required this.selectedId,
    required this.service,
  });

  @override
  State<_DoctorPicker> createState() => _DoctorPickerState();
}

class _DoctorPickerState extends State<_DoctorPicker> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _hospital = TextEditingController();
  bool _adding = false;
  bool _saving = false;
  int? _fieldId;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _hospital.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final doctor = await widget.service.createDoctor(
        name: _name.text,
        fieldId: _fieldId,
        hospital: _hospital.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(DoctorPick(doctor));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _tile({
    required IconData icon,
    required String title,
    String? subtitle,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: Container(
        width: 42,
        height: 42,
        decoration: const BoxDecoration(color: AppColors.popcornDeep, shape: BoxShape.circle),
        child: Icon(icon, color: AppColors.plum, size: 21),
      ),
      title: Text(title, style: AppTextStyles.jakarta(size: 15, color: AppColors.plum)),
      subtitle: subtitle == null ? null : Text(subtitle, style: AppTextStyles.interText(size: 13)),
      trailing: selected ? const Icon(Icons.check_circle_rounded, color: AppColors.plum) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SheetScaffold(
      title: 'Choose a doctor',
      subtitle: 'Select who prescribed it, or add a new doctor.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _tile(
            icon: Icons.person_off_outlined,
            title: 'No doctor',
            selected: widget.selectedId == null,
            onTap: () => Navigator.of(context).pop(const DoctorPick(null)),
          ),
          for (final d in widget.doctors)
            _tile(
              icon: Icons.medical_services_outlined,
              title: d.name,
              subtitle: d.hospital,
              selected: widget.selectedId == d.id,
              onTap: () => Navigator.of(context).pop(DoctorPick(d)),
            ),
          const Divider(height: 28, color: AppColors.hairline),
          if (!_adding)
            OutlinedButton.icon(
              onPressed: () => setState(() => _adding = true),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add a new doctor'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.plum,
                side: const BorderSide(color: AppColors.hairline),
                minimumSize: const Size.fromHeight(50),
                shape: const StadiumBorder(),
              ),
            )
          else
            Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: sheetFieldDecoration('Doctor name', hint: 'e.g. Dr. Rahman'),
                    validator: (v) {
                      final t = v?.trim() ?? '';
                      if (t.isEmpty) return "Please enter the doctor's name.";
                      if (t.length > 120) return 'Please keep the name under 120 characters.';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _hospital,
                    textCapitalization: TextCapitalization.words,
                    decoration: sheetFieldDecoration('Hospital or clinic (optional)'),
                    validator: (v) =>
                        (v?.trim().length ?? 0) > 160 ? 'Please keep this under 160 characters.' : null,
                  ),
                  if (widget.fields.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text('Specialty (optional)',
                        style: AppTextStyles.jakarta(size: 13, color: AppColors.mutedText)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final f in widget.fields)
                          FilterPill(
                            label: f.name,
                            selected: _fieldId == f.id,
                            onTap: () => setState(() => _fieldId = _fieldId == f.id ? null : f.id),
                          ),
                      ],
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(_error!, style: AppTextStyles.errorText),
                  ],
                  const SizedBox(height: 16),
                  SheetPrimaryButton(
                    label: _saving ? 'Saving...' : 'Save doctor',
                    onPressed: _saving ? () {} : _create,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Small dialog to add a medical field (e.g. "Cardiology"). Returns the new
/// field, or null if cancelled.
Future<FieldRecord?> showNewFieldDialog(BuildContext context, MedicationService service) {
  return showDialog<FieldRecord>(
    context: context,
    builder: (_) => _NewFieldDialog(service: service),
  );
}

class _NewFieldDialog extends StatefulWidget {
  final MedicationService service;
  const _NewFieldDialog({required this.service});

  @override
  State<_NewFieldDialog> createState() => _NewFieldDialogState();
}

class _NewFieldDialogState extends State<_NewFieldDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final field = await widget.service.createField(_name.text);
      if (!mounted) return;
      Navigator.of(context).pop(field);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      title: Text('New medical field',
          style: AppTextStyles.jakarta(size: 19, weight: FontWeight.w700, color: AppColors.plum)),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: sheetFieldDecoration('Field name', hint: 'e.g. Cardiology'),
              validator: (v) {
                final t = v?.trim() ?? '';
                if (t.isEmpty) return 'Please enter a name.';
                if (t.length > 80) return 'Please keep the name under 80 characters.';
                return null;
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: AppTextStyles.errorText),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: AppColors.plum),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _saving ? null : _create,
          style: TextButton.styleFrom(foregroundColor: AppColors.plum),
          child: Text(_saving ? 'Adding...' : 'Add'),
        ),
      ],
    );
  }
}
