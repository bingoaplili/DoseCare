import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/care_models.dart' show MedicineForm;
import '../../models/medication_models.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_labels.dart';
import '../filter_pill.dart';
import '../../models/drug_models.dart';
import '../../services/api_service.dart';
import '../../services/drug_service.dart';
import 'sheet_widgets.dart';

/// Opens the "add a medicine" form used inside the prescription entry
/// screen. Returns the finished [MedicineDraft], or null if dismissed.
///
/// [suggestions] are medicine names the user has entered before; they are
/// offered as one-tap chips while typing.
Future<MedicineDraft?> showMedicineEntrySheet(
  BuildContext context, {
  required List<String> suggestions,
  MedicineDraft? initial,
}) {
  return showDoseCareSheet<MedicineDraft>(
    context,
    (_) => _MedicineEntryForm(suggestions: suggestions, initial: initial),
  );
}

class _MedicineEntryForm extends StatefulWidget {
  final List<String> suggestions;
  final MedicineDraft? initial;
  const _MedicineEntryForm({required this.suggestions, this.initial});

  @override
  State<_MedicineEntryForm> createState() => _MedicineEntryFormState();
}

class _MedicineEntryFormState extends State<_MedicineEntryForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _strength;

  // Week 11: optional medicine-database suggestions for the typed name.
  final _drugService = DrugService();
  Timer? _brandTimer;
  List<DrugBrand> _brandHits = const [];
  DrugBrand? _pickedBrand;
  late final TextEditingController _amount;
  late final TextEditingController _duration;
  late final TextEditingController _notes;
  late final TextEditingController _stockQuantity;
  late MedicineDraft _draft;

  bool _specificDays = false;
  bool _addStock = false;
  late StockUnit _stockUnit;
  String? _slotError;
  String? _repeatError;
  final Map<ScheduleSlot, String> _timeErrors = {};

  @override
  void initState() {
    super.initState();
    _draft = (widget.initial ?? MedicineDraft()).copy();
    _name = TextEditingController(text: _draft.name)..addListener(_onNameChanged);
    _strength = TextEditingController(text: _draft.strength);
    _amount = TextEditingController(text: formatAmount(_draft.doseAmount));
    _duration = TextEditingController(text: _draft.durationDays?.toString() ?? '');
    _notes = TextEditingController(text: _draft.notes);
    _stockQuantity = TextEditingController(
      text: _draft.stock == null ? '' : formatAmount(_draft.stock!.quantity),
    );
    _specificDays = _draft.repeatDays.isNotEmpty;
    _addStock = _draft.stock != null;
    _stockUnit = _draft.stock?.unit ?? StockUnit.forForm(_draft.form);
  }

  @override
  void dispose() {
    _brandTimer?.cancel();
    _name.dispose();
    _strength.dispose();
    _amount.dispose();
    _duration.dispose();
    _notes.dispose();
    _stockQuantity.dispose();
    super.dispose();
  }

  double? _parse(String text) => double.tryParse(text.trim().replaceAll(',', '.'));

  List<String> get _matchingSuggestions {
    final query = _name.text.trim().toLowerCase();
    return widget.suggestions
        .where((s) => s.toLowerCase() != query && (query.isEmpty || s.toLowerCase().contains(query)))
        .take(5)
        .toList();
  }

  void _useSuggestion(String name) {
    _name.value = TextEditingValue(
      text: name,
      selection: TextSelection.collapsed(offset: name.length),
    );
  }

  Future<void> _pickTime(ScheduleSlot slot) async {
    final picked = await showTimePicker(context: context, initialTime: _draft.timeFor(slot));
    if (picked == null || !mounted) return;
    setState(() {
      if (slot.contains(picked)) {
        _draft.times[slot] = picked;
        _timeErrors.remove(slot);
      } else {
        _timeErrors[slot] = 'Choose a time between ${slot.windowLabel}.';
      }
    });
  }

  void _save() {
    final formOk = _formKey.currentState!.validate();
    var extrasOk = true;

    if (_draft.frequency == DoseFrequency.custom && _draft.customSlots.isEmpty) {
      _slotError = 'Choose at least one time of day.';
      extrasOk = false;
    } else {
      _slotError = null;
    }
    if (_specificDays && _draft.repeatDays.isEmpty) {
      _repeatError = 'Choose at least one day.';
      extrasOk = false;
    } else {
      _repeatError = null;
    }
    setState(() {});
    if (!formOk || !extrasOk) return;

    _draft
      ..name = _name.text.trim()
      ..strength = _strength.text.trim()
      ..doseAmount = _parse(_amount.text) ?? 1
      ..durationDays = _duration.text.trim().isEmpty ? null : int.parse(_duration.text.trim())
      ..notes = _notes.text.trim();
    if (!_specificDays) _draft.repeatDays.clear();

    final previous = widget.initial?.stock;
    _draft.stock = _addStock
        ? StockDraft(
            quantity: _parse(_stockQuantity.text) ?? 0,
            unit: _stockUnit,
            lowStockThreshold: previous?.lowStockThreshold ?? 5,
            remindBeforeDays: previous?.remindBeforeDays ?? 3,
            expiryDate: previous?.expiryDate,
          )
        : null;

    Navigator.of(context).pop(_draft);
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: AppTextStyles.jakarta(size: 13, color: AppColors.mutedText)),
      );

  Widget _errorText(String text) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(text, style: AppTextStyles.errorText),
      );

  void _onNameChanged() {
    setState(() {});
    final picked = _pickedBrand;
    if (picked != null && _name.text.trim().toLowerCase() != picked.brandName.toLowerCase()) {
      // The user typed something else: stop claiming a database match.
      _pickedBrand = null;
      _draft.brandId = null;
    }
    _brandTimer?.cancel();
    final text = _name.text.trim();
    if (text.length < 2 || _pickedBrand != null) {
      if (_brandHits.isNotEmpty) setState(() => _brandHits = const []);
      return;
    }
    _brandTimer = Timer(const Duration(milliseconds: 400), () async {
      try {
        final hits = await _drugService.search(text, limit: 5);
        if (mounted && _name.text.trim() == text) setState(() => _brandHits = hits);
      } on ApiException {
        // Suggestions are optional; typing by hand always works.
      }
    });
  }

  void _pickBrand(DrugBrand b) {
    setState(() {
      _pickedBrand = b;
      _draft.brandId = b.id;
      _brandHits = const [];
      _name.text = b.brandName;
      _strength.text = b.strengthLabel ?? _strength.text;
      _draft.form = b.form;
    });
  }

  @override
  Widget build(BuildContext context) {
    final suggestions = _matchingSuggestions;
    final slots = _draft.effectiveSlots;

    return SheetScaffold(
      title: widget.initial == null ? 'Add medicine' : 'Edit medicine',
      subtitle: 'Enter it as written on the prescription. We build the daily schedule for you.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Medicine name', hint: 'e.g. Napa').copyWith(
                helperText: _pickedBrand == null ? null : 'Generic: ${_pickedBrand!.genericName}',
              ),
              validator: (v) {
                final t = v?.trim() ?? '';
                if (t.isEmpty) return 'Please enter the medicine name.';
                if (t.length < 2) return 'Please enter at least 2 characters.';
                if (t.length > 120) return 'Please keep the name under 120 characters.';
                return null;
              },
            ),
            if (_brandHits.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text('From the medicine database', style: AppTextStyles.jakarta(size: 12.5, color: AppColors.mutedText)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final b in _brandHits)
                    FilterPill(label: '${b.title} · ${b.genericName}', icon: Icons.local_pharmacy_outlined, selected: false, onTap: () => _pickBrand(b)),
                ],
              ),
            ],
            if (suggestions.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in suggestions)
                    FilterPill(
                      label: s,
                      icon: Icons.history_rounded,
                      selected: false,
                      onTap: () => _useSuggestion(s),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            TextFormField(
              controller: _strength,
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Strength (optional)', hint: 'e.g. 500 mg'),
              validator: (v) =>
                  (v?.trim().length ?? 0) > 60 ? 'Please keep the strength under 60 characters.' : null,
            ),
            const SizedBox(height: 16),
            _label('Form'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in MedicineForm.values)
                  FilterPill(
                    label: f.label,
                    icon: f.icon,
                    selected: _draft.form == f,
                    onTap: () => setState(() {
                      _draft.form = f;
                      _stockUnit = StockUnit.forForm(f);
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Amount per dose').copyWith(
                suffixText: StockUnit.forForm(_draft.form).plural,
              ),
              validator: (v) {
                final n = _parse(v ?? '');
                if (n == null) return 'Please enter a number, for example 1 or 0.5.';
                if (n <= 0) return 'The amount must be more than zero.';
                if (n > 1000) return 'Please enter a smaller amount.';
                return null;
              },
            ),
            const SizedBox(height: 18),
            _label('How often'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in DoseFrequency.values)
                  FilterPill(
                    label: f.label,
                    selected: _draft.frequency == f,
                    onTap: () => setState(() {
                      _draft.frequency = f;
                      _timeErrors.clear();
                      _slotError = null;
                    }),
                  ),
              ],
            ),
            if (_draft.frequency == DoseFrequency.custom) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in ScheduleSlot.values)
                    FilterPill(
                      label: s.label,
                      icon: s.icon,
                      selected: _draft.customSlots.contains(s),
                      onTap: () => setState(() {
                        if (!_draft.customSlots.remove(s)) _draft.customSlots.add(s);
                        _timeErrors.remove(s);
                        _slotError = null;
                      }),
                    ),
                ],
              ),
              if (_slotError != null) _errorText(_slotError!),
            ],
            if (slots.isNotEmpty) ...[
              const SizedBox(height: 16),
              _label('Dose times'),
              for (final slot in slots) _timeRow(slot),
            ],
            const SizedBox(height: 16),
            _label('Food'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in FoodInstruction.values)
                  FilterPill(
                    label: f.label,
                    selected: _draft.food == f,
                    onTap: () => setState(() => _draft.food = f),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _duration,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Course length in days (optional)', hint: 'Leave empty if ongoing'),
              validator: (v) {
                final t = v?.trim() ?? '';
                if (t.isEmpty) return null;
                final n = int.tryParse(t);
                if (n == null || n < 1 || n > 3650) return 'Please enter between 1 and 3650 days.';
                return null;
              },
            ),
            const SizedBox(height: 16),
            _label('Repeat'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilterPill(
                  label: 'Every day',
                  selected: !_specificDays,
                  onTap: () => setState(() {
                    _specificDays = false;
                    _repeatError = null;
                  }),
                ),
                FilterPill(
                  label: 'Specific days',
                  selected: _specificDays,
                  onTap: () => setState(() => _specificDays = true),
                ),
              ],
            ),
            if (_specificDays) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < 7; i++)
                    FilterPill(
                      label: DateLabels.weekdayShort(i),
                      selected: _draft.repeatDays.contains(i),
                      onTap: () => setState(() {
                        if (!_draft.repeatDays.remove(i)) _draft.repeatDays.add(i);
                        _repeatError = null;
                      }),
                    ),
                ],
              ),
              if (_repeatError != null) _errorText(_repeatError!),
            ],
            const SizedBox(height: 16),
            TextFormField(
              controller: _notes,
              maxLines: 2,
              decoration: sheetFieldDecoration('Notes (optional)', hint: 'e.g. Avoid dairy'),
              validator: (v) =>
                  (v?.trim().length ?? 0) > 255 ? 'Please keep the notes under 255 characters.' : null,
            ),
            const SizedBox(height: 16),
            _label('Stock'),
            FilterPill(
              label: 'Enter current stock',
              icon: Icons.inventory_2_outlined,
              selected: _addStock,
              onTap: () => setState(() => _addStock = !_addStock),
            ),
            if (_addStock) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _stockQuantity,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: sheetFieldDecoration('How many do you have?').copyWith(
                  suffixText: _stockUnit.plural,
                ),
                validator: (v) {
                  if (!_addStock) return null;
                  final n = _parse(v ?? '');
                  if (n == null || n < 0) return 'Please enter a quantity, for example 30.';
                  if (n > 100000) return 'Please enter a smaller quantity.';
                  return null;
                },
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final u in StockUnit.values)
                    FilterPill(
                      label: u.plural,
                      selected: _stockUnit == u,
                      onTap: () => setState(() => _stockUnit = u),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 18),
            _preview(slots),
            const SizedBox(height: 18),
            SheetPrimaryButton(
              label: widget.initial == null ? 'Add medicine' : 'Save changes',
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }

  Widget _timeRow(ScheduleSlot slot) {
    final time = _draft.timeFor(slot);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(slot.icon, size: 20, color: AppColors.plum),
              const SizedBox(width: 10),
              Expanded(child: Text(slot.label, style: AppTextStyles.jakarta(size: 14, color: AppColors.plum))),
              OutlinedButton(
                onPressed: () => _pickTime(slot),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(108, 40),
                  foregroundColor: AppColors.plum,
                  side: const BorderSide(color: AppColors.hairline),
                  shape: const StadiumBorder(),
                ),
                child: Text(DateLabels.clock12(time.hour, time.minute)),
              ),
            ],
          ),
          if (_timeErrors[slot] != null) _errorText(_timeErrors[slot]!),
        ],
      ),
    );
  }

  Widget _preview(List<ScheduleSlot> slots) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.popcorn,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Schedule preview', style: AppTextStyles.jakarta(size: 13, color: AppColors.plum)),
          const SizedBox(height: 6),
          if (slots.isEmpty)
            Text('Choose a time of day to see the schedule.', style: AppTextStyles.interText(size: 13))
          else
            for (final s in slots)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  '${s.label} · ${DateLabels.clock12(_draft.timeFor(s).hour, _draft.timeFor(s).minute)}'
                  '${_draft.food == FoodInstruction.noPreference ? '' : ' · ${_draft.food.label}'}',
                  style: AppTextStyles.interText(size: 13.5, color: AppColors.inkPlum),
                ),
              ),
        ],
      ),
    );
  }
}
