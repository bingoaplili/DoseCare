import 'package:flutter/material.dart';
import '../../widgets/app_background.dart';

import '../../models/medication_models.dart';
import '../../services/api_service.dart';
import '../../services/medication_service.dart';
import '../../state/care_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_labels.dart';
import '../../widgets/dashboard/dashboard_card.dart';
import '../../widgets/filter_pill.dart';
import '../../widgets/sheets/medicine_entry_sheet.dart';
import '../../widgets/sheets/picker_sheets.dart';

/// Quick prescription entry (Week 5): choose doctor and field, add one or
/// more medicines, and DoseCare generates each medicine's schedule.
class PrescriptionEntryScreen extends StatefulWidget {
  final CareController care;
  const PrescriptionEntryScreen({super.key, required this.care});

  @override
  State<PrescriptionEntryScreen> createState() => _PrescriptionEntryScreenState();
}

class _PrescriptionEntryScreenState extends State<PrescriptionEntryScreen> {
  final _service = MedicationService();
  final _notes = TextEditingController();

  List<FieldRecord> _fields = [];
  List<DoctorRecord> _doctors = [];
  bool _catalogLoading = true;
  String? _catalogError;

  int? _doctorId;
  int? _fieldId;
  late DateTime _prescriptionDate;
  late DateTime _startDate;
  final List<MedicineDraft> _medicines = [];
  String? _medicinesError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _prescriptionDate = DateTime(now.year, now.month, now.day);
    _startDate = _prescriptionDate;
    _loadCatalog();
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _loadCatalog() async {
    setState(() {
      _catalogLoading = true;
      _catalogError = null;
    });
    try {
      final fieldsFuture = _service.fields();
      final doctorsFuture = _service.doctors();
      await Future.wait([fieldsFuture, doctorsFuture]);
      final fields = await fieldsFuture;
      final doctors = await doctorsFuture;
      if (!mounted) return;
      setState(() {
        _fields = fields;
        _doctors = doctors;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _catalogError = e.message);
    } finally {
      if (mounted) setState(() => _catalogLoading = false);
    }
  }

  DoctorRecord? get _selectedDoctor {
    for (final d in _doctors) {
      if (d.id == _doctorId) return d;
    }
    return null;
  }

  Future<void> _chooseDoctor() async {
    final pick = await showDoctorPicker(
      context,
      doctors: _doctors,
      fields: _fields,
      selectedId: _doctorId,
      service: _service,
    );
    if (pick == null || !mounted) return;
    final doctor = pick.doctor;
    setState(() {
      if (doctor == null) {
        _doctorId = null;
        return;
      }
      if (!_doctors.any((d) => d.id == doctor.id)) _doctors = [..._doctors, doctor];
      _doctorId = doctor.id;
      if (_fieldId == null && doctor.fieldId != null) _fieldId = doctor.fieldId;
    });
  }

  Future<void> _addField() async {
    final field = await showNewFieldDialog(context, _service);
    if (field == null || !mounted) return;
    setState(() {
      _fields = [..._fields, field];
      _fieldId = field.id;
    });
  }

  Future<void> _pickDate({required bool isStart}) async {
    final today = DateTime.now();
    final base = DateTime(today.year, today.month, today.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _startDate : _prescriptionDate,
      firstDate: isStart ? base.subtract(const Duration(days: 30)) : DateTime(2000),
      lastDate: isStart ? base.add(const Duration(days: 365)) : base,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
      } else {
        _prescriptionDate = picked;
      }
    });
  }

  Future<void> _addMedicine({int? editIndex}) async {
    final result = await showMedicineEntrySheet(
      context,
      suggestions: [
        ...widget.care.knownMedicineNames,
        for (final m in _medicines) m.name,
      ].toSet().toList(),
      initial: editIndex == null ? null : _medicines[editIndex],
    );
    if (result == null || !mounted) return;
    setState(() {
      _medicinesError = null;
      if (editIndex == null) {
        _medicines.add(result);
      } else {
        _medicines[editIndex] = result;
      }
    });
  }

  Future<void> _save({required bool asDraft}) async {
    if (_medicines.isEmpty) {
      setState(() => _medicinesError = 'Add at least one medicine.');
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _saving = true);
    try {
      await _service.createPrescription(
        PrescriptionDraft(
          doctorId: _doctorId,
          fieldId: _fieldId,
          prescriptionDate: _prescriptionDate,
          startDate: _startDate,
          notes: _notes.text,
          asDraft: asDraft,
          medicines: _medicines,
        ),
        DateTime.now(),
      );
      await widget.care.refresh();
      navigator.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(asDraft
              ? 'Draft saved. Activate it when you are ready to start.'
              : 'Prescription saved. Your schedule is ready.'),
        ));
    } on ApiException catch (e) {
      if (mounted) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.message), backgroundColor: AppColors.error));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _section(String title, List<Widget> children) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DashboardCard(
        radius: 26,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AppTextStyles.jakarta(size: 16, weight: FontWeight.w700, color: AppColors.plum)),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _selectorTile({
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.fieldFill,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.hairline),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.plum),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: AppTextStyles.interText(size: 12)),
                  Text(value, style: AppTextStyles.jakarta(size: 15, color: AppColors.inkPlum)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.mutedText),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final doctor = _selectedDoctor;

    return AppScaffold(variant: 1,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text('New prescription', style: AppTextStyles.sectionHeading),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              _section('Doctor & medical field', [
                if (_catalogLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else ...[
                  if (_catalogError != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Expanded(child: Text(_catalogError!, style: AppTextStyles.errorText)),
                          TextButton(onPressed: _loadCatalog, child: const Text('Retry')),
                        ],
                      ),
                    ),
                  _selectorTile(
                    icon: Icons.medical_services_outlined,
                    label: 'Doctor',
                    value: doctor?.name ?? 'Choose a doctor (optional)',
                    onTap: _chooseDoctor,
                  ),
                  const SizedBox(height: 14),
                  Text('Medical field',
                      style: AppTextStyles.jakarta(size: 13, color: AppColors.mutedText)),
                  const SizedBox(height: 8),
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
                      FilterPill(
                        label: 'New field',
                        icon: Icons.add_rounded,
                        selected: false,
                        onTap: _addField,
                      ),
                    ],
                  ),
                ],
              ]),
              _section('Dates', [
                _selectorTile(
                  icon: Icons.event_note_outlined,
                  label: 'Prescription date',
                  value: DateLabels.shortDate(_prescriptionDate),
                  onTap: () => _pickDate(isStart: false),
                ),
                const SizedBox(height: 10),
                _selectorTile(
                  icon: Icons.play_circle_outline_rounded,
                  label: 'Start taking from',
                  value: DateLabels.shortDate(_startDate),
                  onTap: () => _pickDate(isStart: true),
                ),
              ]),
              _section('Medicines', [
                if (_medicines.isEmpty)
                  Text(
                    'Add each medicine on the prescription. DoseCare builds its morning, afternoon and night schedule automatically.',
                    style: AppTextStyles.interText(size: 13.5, height: 1.45),
                  ),
                for (var i = 0; i < _medicines.length; i++) _medicineTile(i),
                if (_medicinesError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_medicinesError!, style: AppTextStyles.errorText),
                  ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _saving ? null : () => _addMedicine(),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add medicine'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.plum,
                    side: const BorderSide(color: AppColors.plum, width: 1.2),
                    minimumSize: const Size.fromHeight(50),
                    shape: const StadiumBorder(),
                  ),
                ),
              ]),
              _section('Notes', [
                TextField(
                  controller: _notes,
                  maxLines: 3,
                  maxLength: 500,
                  decoration: InputDecoration(
                    hintText: 'Anything else from the doctor (optional)',
                    filled: true,
                    fillColor: AppColors.fieldFill,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: const BorderSide(color: AppColors.hairline),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: const BorderSide(color: AppColors.hairline),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: const BorderSide(color: AppColors.plum, width: 1.5),
                    ),
                  ),
                ),
              ]),
              ElevatedButton(
                onPressed: _saving ? null : () => _save(asDraft: false),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.plum,
                  foregroundColor: AppColors.card,
                  minimumSize: const Size.fromHeight(54),
                  shape: const StadiumBorder(),
                  elevation: 0,
                  textStyle: AppTextStyles.jakarta(size: 15),
                ),
                child: _saving
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.card),
                      )
                    : const Text('Save prescription'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: _saving ? null : () => _save(asDraft: true),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.plum,
                  side: const BorderSide(color: AppColors.hairline),
                  minimumSize: const Size.fromHeight(50),
                  shape: const StadiumBorder(),
                ),
                child: const Text('Save as draft'),
              ),
              const SizedBox(height: 8),
              Text(
                'A draft is kept but does not create reminders until you activate it.',
                textAlign: TextAlign.center,
                style: AppTextStyles.interText(size: 12.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _medicineTile(int index) {
    final m = _medicines[index];
    final detail = [
      if (m.strength.trim().isNotEmpty) m.strength.trim(),
      m.form.label,
      StockUnit.forForm(m.form).phrase(m.doseAmount),
    ].join(' • ');
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
      decoration: BoxDecoration(
        color: AppColors.fieldFill,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: AppColors.popcornDeep, borderRadius: BorderRadius.circular(14)),
            child: Icon(m.form.icon, size: 21, color: AppColors.plum),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.name, style: AppTextStyles.jakarta(size: 15, color: AppColors.plum)),
                Text(detail, style: AppTextStyles.interText(size: 12.5)),
                Text(m.schedulePreview, style: AppTextStyles.interText(size: 12.5, color: AppColors.olive)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined, size: 20, color: AppColors.mutedText),
            onPressed: _saving ? null : () => _addMedicine(editIndex: index),
          ),
          IconButton(
            tooltip: 'Remove',
            icon: const Icon(Icons.close_rounded, size: 20, color: AppColors.mutedText),
            onPressed: _saving ? null : () => setState(() => _medicines.removeAt(index)),
          ),
        ],
      ),
    );
  }
}
