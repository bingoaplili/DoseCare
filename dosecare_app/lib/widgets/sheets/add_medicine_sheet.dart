import 'package:flutter/material.dart';
import '../../models/care_models.dart';
import '../../state/care_store.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../filter_pill.dart';
import 'sheet_widgets.dart';

Future<void> showAddMedicineSheet(BuildContext context, CareStore store) {
  return showDoseCareSheet<void>(context, (_) => _AddMedicineForm(store: store));
}

class _AddMedicineForm extends StatefulWidget {
  final CareStore store;
  const _AddMedicineForm({required this.store});

  @override
  State<_AddMedicineForm> createState() => _AddMedicineFormState();
}

class _AddMedicineFormState extends State<_AddMedicineForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _strength = TextEditingController();
  final _instructions = TextEditingController();
  MedicineForm _form = MedicineForm.tablet;

  @override
  void dispose() {
    _name.dispose();
    _strength.dispose();
    _instructions.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final name = _name.text.trim();
    widget.store.addMedicine(
      name: name,
      strength: _strength.text,
      form: _form,
      instructions: _instructions.text,
    );
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('$name has been added to your medicines.')));
  }

  @override
  Widget build(BuildContext context) {
    return SheetScaffold(
      title: 'Add medicine',
      subtitle: 'Enter the details exactly as shown on the packaging.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Medicine name', hint: 'e.g. Paracetamol'),
              validator: (v) {
                final t = v?.trim() ?? '';
                if (t.isEmpty) return 'Please enter the medicine name.';
                if (t.length < 2) return 'Please enter at least 2 characters.';
                if (t.length > 80) return 'Please keep the name under 80 characters.';
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _strength,
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Strength (optional)', hint: 'e.g. 500 mg'),
              validator: (v) => (v?.trim().length ?? 0) > 40 ? 'Please keep the strength under 40 characters.' : null,
            ),
            const SizedBox(height: 16),
            Text('Form', style: AppTextStyles.jakarta(size: 13, color: AppColors.mutedText)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in MedicineForm.values)
                  FilterPill(label: f.label, icon: f.icon, selected: _form == f, onTap: () => setState(() => _form = f)),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _instructions,
              maxLines: 2,
              textInputAction: TextInputAction.done,
              decoration: sheetFieldDecoration('Instructions (optional)', hint: 'e.g. Take with food'),
              validator: (v) => (v?.trim().length ?? 0) > 140 ? 'Please keep the instructions under 140 characters.' : null,
            ),
            const SizedBox(height: 18),
            const SheetNote(
              text: 'For now, medicines you add are stored on this device for this session only '
                  'and are not saved to your account.',
            ),
            const SizedBox(height: 18),
            SheetPrimaryButton(label: 'Add medicine', onPressed: _save),
          ],
        ),
      ),
    );
  }
}
