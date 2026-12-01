import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../models/care_models.dart' show MedicineForm;
import '../../models/drug_models.dart';
import '../../models/medication_models.dart';
import '../../services/api_service.dart';
import '../../services/medication_service.dart';
import '../../services/records_service.dart';
import '../../state/care_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/toast.dart';
import '../../widgets/app_button.dart';
import '../../widgets/dashboard/dashboard_card.dart';
import '../../widgets/filter_pill.dart';
import '../../widgets/record_card.dart';
import '../../widgets/sheets/form_fields.dart';
import '../../widgets/sheets/sheet_widgets.dart' show sheetFieldDecoration;
import '../../widgets/sub_page.dart';

/// One medicine being reviewed. Holds the suggestion from the scan plus the
/// user's corrections.
class _EditItem {
  final String rawLine;
  final TextEditingController name;
  final TextEditingController strength;
  final TextEditingController duration;
  final TextEditingController purchased = TextEditingController(); // "Different brand?" (what was actually bought)
  bool differentBrand = false;
  MedicineForm form;
  double? dose;
  DoseFrequency? frequency;
  Set<ScheduleSlot> slots;
  FoodInstruction food;
  int? brandId;
  ScanCandidate? selected;
  List<ScanCandidate> candidates;
  Set<String> uncertain;
  String matchStatus;
  List<String> notes;

  _EditItem({
    required this.rawLine,
    required String name,
    required String strength,
    required String duration,
    required this.form,
    required this.dose,
    required this.frequency,
    required this.slots,
    required this.food,
    required this.brandId,
    required this.selected,
    required this.candidates,
    required this.uncertain,
    required this.matchStatus,
    required this.notes,
  })  : name = TextEditingController(text: name),
        strength = TextEditingController(text: strength),
        duration = TextEditingController(text: duration);

  factory _EditItem.fromScan(ScanItem i) {
    final freq = DoseFrequency.values.where((f) => f.api == i.frequency).toList();
    return _EditItem(
      rawLine: i.rawLine,
      name: i.selected?.brandName ?? i.name,
      strength: i.selected?.strengthLabel ?? i.strength ?? '',
      duration: i.durationDays?.toString() ?? '',
      form: MedicineForm.values.where((f) => f.name == i.form).firstOrNull ?? MedicineForm.tablet,
      dose: i.doseAmount,
      frequency: freq.isEmpty ? null : freq.first,
      slots: {for (final s in i.customSlots) ScheduleSlot.fromApi(s)},
      food: FoodInstruction.fromApi(i.food ?? 'any'),
      brandId: i.selected?.brandId,
      selected: i.selected,
      candidates: i.candidates,
      uncertain: i.uncertainFields.toSet(),
      matchStatus: i.matchStatus,
      notes: i.instructions,
    );
  }

  factory _EditItem.blank() => _EditItem(
        rawLine: '',
        name: '',
        strength: '',
        duration: '',
        form: MedicineForm.tablet,
        dose: 1,
        frequency: null,
        slots: <ScheduleSlot>{},
        food: FoodInstruction.noPreference,
        brandId: null,
        selected: null,
        candidates: const [],
        uncertain: {'frequency'},
        matchStatus: 'unknown',
        notes: const [],
      );

  void dispose() {
    name.dispose();
    strength.dispose();
    duration.dispose();
    purchased.dispose();
  }

  /// What is still missing before this medicine can be saved.
  String? get problem {
    if (name.text.trim().isEmpty) return 'Enter the medicine name.';
    if (frequency == null) return 'Choose how often it is taken.';
    if (frequency == DoseFrequency.custom && slots.isEmpty) return 'Choose at least one time of day.';
    if (dose == null || dose! <= 0) return 'Set the dose amount.';
    final text = duration.text.trim();
    if (text.isNotEmpty) {
      final days = int.tryParse(text);
      if (days == null || days < 1 || days > 3650) return 'Duration must be between 1 and 3650 days.';
    }
    return null;
  }

  MedicineDraft toDraft() => MedicineDraft(
        name: name.text.trim(),
        strength: strength.text.trim(),
        form: form,
        doseAmount: dose!,
        frequency: frequency!,
        customSlots: frequency == DoseFrequency.custom ? slots : null,
        food: food,
        durationDays: int.tryParse(duration.text.trim()),
        brandId: brandId,
        // Recorded separately; the prescribed name above is never replaced.
        purchasedBrandName: differentBrand ? purchased.text.trim() : '',
      );
}

/// Step 2: the user reviews, corrects and confirms. Only the "Create
/// prescription" button saves anything.
class ScanReviewScreen extends StatefulWidget {
  final CareController care;
  final ScanResult result;
  final String rawText;
  final Uint8List? imageBytes;
  final String imageName;

  const ScanReviewScreen({
    super.key,
    required this.care,
    required this.result,
    required this.rawText,
    required this.imageBytes,
    required this.imageName,
  });

  @override
  State<ScanReviewScreen> createState() => _ScanReviewScreenState();
}

class _ScanReviewScreenState extends State<ScanReviewScreen> {
  final _records = RecordsService();
  final _medication = MedicationService();

  late final List<_EditItem> _items = [for (final i in widget.result.items) _EditItem.fromScan(i)];
  List<DoctorRecord> _doctors = const [];
  List<FieldRecord> _fields = const [];
  int? _doctorId;
  int? _fieldId;
  DateTime _date = DateTime.now();
  bool _checked = false;
  bool _attach = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadChoices();
  }

  @override
  void dispose() {
    for (final i in _items) {
      i.dispose();
    }
    super.dispose();
  }

  Future<void> _loadChoices() async {
    try {
      final results = await Future.wait([_records.doctors(), _records.fields()]);
      if (!mounted) return;
      final doctors = results[0] as List<DoctorRecord>;
      final guess = widget.result.doctorName?.toLowerCase();
      setState(() {
        _doctors = doctors;
        _fields = results[1] as List<FieldRecord>;
        if (guess != null && guess.isNotEmpty) {
          _doctorId = doctors.where((d) => d.name.toLowerCase().contains(guess)).firstOrNull?.id;
        }
      });
    } on ApiException {
      // Doctor and field are optional.
    }
  }

  void _pick(_EditItem item, ScanCandidate c) {
    setState(() {
      item.name.text = c.brandName;
      item.strength.text = c.strengthLabel ?? item.strength.text;
      item.brandId = c.brandId;
      item.selected = c;
      item.matchStatus = 'matched';
      item.uncertain.remove('name');
    });
  }

  void _nameEdited(_EditItem item) {
    final sel = item.selected;
    if (sel != null && item.name.text.trim().toLowerCase() != sel.brandName.toLowerCase()) {
      setState(() {
        item.selected = null;
        item.brandId = null;
        item.matchStatus = 'unknown';
        item.uncertain.add('name');
      });
    }
  }

  String? get _firstProblem {
    if (_items.isEmpty) return 'There are no medicines to save. Add one, or go back.';
    for (var i = 0; i < _items.length; i++) {
      final p = _items[i].problem;
      if (p != null) return 'Medicine ${i + 1}: $p';
    }
    return null;
  }

  Future<void> _create() async {
    final problem = _firstProblem;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    if (!_checked) {
      setState(() => _error = 'Please confirm that you checked the details against the prescription.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final today = DateTime.now();
    try {
      final rx = await _medication.createPrescription(
        PrescriptionDraft(
          doctorId: _doctorId,
          fieldId: _fieldId,
          prescriptionDate: _date,
          startDate: DateTime(today.year, today.month, today.day),
          notes: 'Created from a scanned prescription.',
          asDraft: false,
          medicines: [for (final i in _items) i.toDraft()],
        ),
        today,
      );
      var attachMessage = '';
      final bytes = widget.imageBytes;
      if (_attach && bytes != null) {
        try {
          await _records.uploadAttachment(rx.id, bytes, widget.imageName);
        } on ApiException catch (e) {
          attachMessage = ' The photo could not be attached: ${e.message}';
        }
      }
      await widget.care.refresh();
      if (!mounted) return;
      showToast(context, 'Prescription saved.$attachMessage');
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SubPage(
      title: 'Review Prescription',
      children: [
        DashboardCard(
          color: AppColors.popcorn,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.fact_check_outlined, color: AppColors.plum),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.result.notice.isEmpty
                      ? 'Check every detail. Nothing is saved until you confirm.'
                      : '${widget.result.notice} Nothing is saved until you confirm.',
                  style: AppTextStyles.interText(size: 13.5, color: AppColors.popcornInk, height: 1.45),
                ),
              ),
            ],
          ),
        ),
        const SectionTitle('Prescription'),
        DropdownButtonFormField<int?>(
          initialValue: _doctorId,
          isExpanded: true,
          decoration: sheetFieldDecoration('Doctor (optional)'),
          items: [
            const DropdownMenuItem<int?>(value: null, child: Text('No doctor')),
            for (final d in _doctors) DropdownMenuItem<int?>(value: d.id, child: Text(d.name)),
          ],
          onChanged: (v) => setState(() => _doctorId = v),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int?>(
          initialValue: _fieldId,
          isExpanded: true,
          decoration: sheetFieldDecoration('Medical field (optional)'),
          items: [
            const DropdownMenuItem<int?>(value: null, child: Text('No field')),
            for (final f in _fields) DropdownMenuItem<int?>(value: f.id, child: Text(f.name)),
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
        SectionTitle('Medicines (${_items.length})'),
        for (var i = 0; i < _items.length; i++) ...[
          _ItemCard(
            index: i,
            item: _items[i],
            onChanged: () => setState(() {}),
            onPick: (c) => _pick(_items[i], c),
            onNameEdited: () => _nameEdited(_items[i]),
            onRemove: () => setState(() {
              _items.removeAt(i).dispose();
            }),
          ),
          const SizedBox(height: 12),
        ],
        OutlinedButton.icon(
          onPressed: () => setState(() => _items.add(_EditItem.blank())),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Add a medicine manually'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.plum,
            side: const BorderSide(color: AppColors.hairline),
            minimumSize: const Size.fromHeight(50),
            shape: const StadiumBorder(),
          ),
        ),
        if (widget.result.unparsedLines.isNotEmpty)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text("Lines DoseCare couldn't use (${widget.result.unparsedLines.length})",
                style: AppTextStyles.jakarta(size: 14, color: AppColors.plum)),
            children: [
              for (final l in widget.result.unparsedLines)
                Align(alignment: Alignment.centerLeft, child: Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(l, style: AppTextStyles.interText(size: 13)))),
            ],
          ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text('Show the text that was read', style: AppTextStyles.jakarta(size: 14, color: AppColors.plum)),
          children: [Align(alignment: Alignment.centerLeft, child: SelectableText(widget.rawText, style: AppTextStyles.interText(size: 13)))],
        ),
        const SizedBox(height: 8),
        if (widget.imageBytes != null)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Attach the scanned photo to this prescription', style: AppTextStyles.interText(size: 14, color: AppColors.inkPlum)),
            value: _attach,
            onChanged: (v) => setState(() => _attach = v),
          ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(
            'I checked these medicines, doses and times against the prescription.',
            style: AppTextStyles.interText(size: 14, color: AppColors.inkPlum),
          ),
          value: _checked,
          onChanged: (v) => setState(() => _checked = v ?? false),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: AppTextStyles.errorText),
        ],
        const SizedBox(height: 14),
        AppButton(
          label: 'Create prescription',
          trailingIcon: Icons.check_rounded,
          isLoading: _saving,
          onPressed: _saving ? null : _create,
        ),
      ],
    );
  }
}

class _ItemCard extends StatelessWidget {
  final int index;
  final _EditItem item;
  final VoidCallback onChanged;
  final void Function(ScanCandidate) onPick;
  final VoidCallback onNameEdited;
  final VoidCallback onRemove;

  const _ItemCard({
    required this.index,
    required this.item,
    required this.onChanged,
    required this.onPick,
    required this.onNameEdited,
    required this.onRemove,
  });

  bool _flag(String field) => item.uncertain.contains(field);

  @override
  Widget build(BuildContext context) {
    final status = _statusChip();
    final sel = item.selected;
    return DashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Medicine ${index + 1}', style: AppTextStyles.jakarta(size: 15, weight: FontWeight.w700, color: AppColors.plum))),
              status,
              IconButton(tooltip: 'Remove this medicine', icon: const Icon(Icons.delete_outline_rounded, color: AppColors.mutedText), onPressed: onRemove),
            ],
          ),
          if (item.rawLine.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text('Read as: "${item.rawLine}"', style: AppTextStyles.interText(size: 12.5, color: AppColors.mutedText)),
            ),
          TextField(
            controller: item.name,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => onNameEdited(),
            decoration: sheetFieldDecoration('Medicine name').copyWith(
              helperText: sel != null ? 'Generic: ${sel.genericName}${sel.manufacturer == null ? '' : ' • ${sel.manufacturer}'}' : (_flag('name') ? 'Not matched to the medicine database. Check the spelling.' : null),
              helperMaxLines: 2,
            ),
          ),
          if (sel == null && item.candidates.isNotEmpty) ...[
            const SizedBox(height: 8),
            const ChipGroupLabel('Did you mean?'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final c in item.candidates) FilterPill(label: '${c.title} · ${c.genericName}', selected: false, onTap: () => onPick(c))],
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: item.strength,
            decoration: sheetFieldDecoration('Strength').copyWith(helperText: _flag('strength') && item.strength.text.trim().isEmpty ? 'Not found in the text.' : null),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () { item.differentBrand = !item.differentBrand; onChanged(); },
              icon: Icon(item.differentBrand ? Icons.expand_less_rounded : Icons.swap_horiz_rounded, size: 18),
              label: const Text('Different brand?'),
            ),
          ),
          if (item.differentBrand) ...[
            TextField(
              controller: item.purchased,
              onChanged: (_) => onChanged(),
              decoration: sheetFieldDecoration('Brand you bought').copyWith(
                helperText: 'The prescription keeps the name above. Reminders will use the brand you enter here.',
              ),
            ),
          ],
          const SizedBox(height: 12),
          const ChipGroupLabel('Form'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final f in MedicineForm.values) FilterPill(label: f.label, icon: f.icon, selected: item.form == f, onTap: () { item.form = f; onChanged(); })],
          ),
          const SizedBox(height: 14),
          _label('How often', warn: item.frequency == null),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in DoseFrequency.values)
                FilterPill(
                  label: f.label,
                  selected: item.frequency == f,
                  onTap: () {
                    item.frequency = f;
                    item.uncertain.remove('frequency');
                    onChanged();
                  },
                ),
            ],
          ),
          if (item.frequency == DoseFrequency.custom) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in ScheduleSlot.values)
                  FilterPill(
                    label: s.label,
                    icon: s.icon,
                    selected: item.slots.contains(s),
                    onTap: () {
                      item.slots.contains(s) ? item.slots.remove(s) : item.slots.add(s);
                      onChanged();
                    },
                  ),
              ],
            ),
          ],
          if (item.frequency != null && item.frequency != DoseFrequency.custom)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                item.frequency!.presetSlots.map((s) => s.label).join(' + '),
                style: AppTextStyles.interText(size: 12.5, color: AppColors.mutedText),
              ),
            ),
          const SizedBox(height: 14),
          _label('Dose each time', warn: item.dose == null),
          Row(
            children: [
              IconButton.filledTonal(
                tooltip: 'Less',
                onPressed: () {
                  final d = (item.dose ?? 1) - 0.5;
                  item.dose = d < 0.5 ? 0.5 : d;
                  item.uncertain.remove('dose');
                  onChanged();
                },
                icon: const Icon(Icons.remove_rounded),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text(
                  item.dose == null ? 'Set dose' : '${item.dose!.toStringAsFixed(item.dose! % 1 == 0 ? 0 : 1)} × ${item.form.label.toLowerCase()}',
                  style: AppTextStyles.jakarta(size: 15, color: item.dose == null ? AppColors.warning : AppColors.plum),
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'More',
                onPressed: () {
                  item.dose = (item.dose ?? 0.5) + 0.5;
                  item.uncertain.remove('dose');
                  onChanged();
                },
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const ChipGroupLabel('With food'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final f in FoodInstruction.values) FilterPill(label: f.label, selected: item.food == f, onTap: () { item.food = f; onChanged(); })],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: item.duration,
            keyboardType: TextInputType.number,
            decoration: sheetFieldDecoration('Duration in days (leave empty if ongoing)').copyWith(
              helperText: _flag('duration') && item.duration.text.trim().isEmpty ? 'No duration found: this will continue until you stop it.' : null,
              helperMaxLines: 2,
            ),
          ),
          for (final n in item.notes)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text(n, style: AppTextStyles.interText(size: 12.5, color: AppColors.warning))),
        ],
      ),
    );
  }

  Widget _label(String text, {required bool warn}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(warn ? '$text  (please choose)' : text,
            style: AppTextStyles.jakarta(size: 13, color: warn ? AppColors.warning : AppColors.mutedText)),
      );

  Widget _statusChip() {
    switch (item.matchStatus) {
      case 'matched':
        return const StatusChip(label: 'Matched', color: AppColors.success);
      case 'uncertain':
        return const StatusChip(label: 'Uncertain', color: AppColors.warning);
      default:
        return const StatusChip(label: 'Not in database', color: AppColors.mutedText);
    }
  }
}
