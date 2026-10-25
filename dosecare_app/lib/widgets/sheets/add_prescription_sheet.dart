import 'package:flutter/material.dart';
import '../../state/care_store.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_labels.dart';
import 'sheet_widgets.dart';

Future<void> showAddPrescriptionSheet(BuildContext context, CareStore store) {
  return showDoseCareSheet<void>(context, (_) => _AddPrescriptionForm(store: store));
}

class _AddPrescriptionForm extends StatefulWidget {
  final CareStore store;
  const _AddPrescriptionForm({required this.store});

  @override
  State<_AddPrescriptionForm> createState() => _AddPrescriptionFormState();
}

class _AddPrescriptionFormState extends State<_AddPrescriptionForm> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _doctor = TextEditingController();
  final _notes = TextEditingController();
  DateTime _date = DateTime.now();

  @override
  void dispose() {
    _title.dispose();
    _doctor.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    widget.store.addPrescription(
      title: _title.text,
      doctor: _doctor.text,
      issueDate: _date,
      notes: _notes.text,
    );
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Your prescription has been added.')));
  }

  @override
  Widget build(BuildContext context) {
    return SheetScaffold(
      title: 'Add prescription',
      subtitle: 'Record the details of a prescription you received.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Title', hint: 'e.g. Annual check-up'),
              validator: (v) {
                final t = v?.trim() ?? '';
                if (t.isEmpty) return 'Please enter a title.';
                if (t.length > 80) return 'Please keep the title under 80 characters.';
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _doctor,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Doctor (optional)'),
              validator: (v) => (v?.trim().length ?? 0) > 80 ? 'Please keep the name under 80 characters.' : null,
            ),
            const SizedBox(height: 14),
            InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: _pickDate,
              child: InputDecorator(
                decoration: sheetFieldDecoration('Date issued').copyWith(
                  suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18, color: AppColors.mutedText),
                ),
                child: Text(DateLabels.shortDate(_date),
                    style: AppTextStyles.interText(size: 15, color: AppColors.inkPlum)),
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _notes,
              maxLines: 3,
              decoration: sheetFieldDecoration('Notes (optional)'),
              validator: (v) => (v?.trim().length ?? 0) > 300 ? 'Please keep the notes under 300 characters.' : null,
            ),
            const SizedBox(height: 18),
            const SheetNote(
              text: 'For now, prescriptions are stored on this device for this session only '
                  'and are not saved to your account. Photo and file attachments are not available.',
            ),
            const SizedBox(height: 18),
            SheetPrimaryButton(label: 'Add prescription', onPressed: _save),
          ],
        ),
      ),
    );
  }
}
