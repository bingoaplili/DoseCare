import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/drug_models.dart';
import '../../services/api_service.dart';
import '../../services/drug_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_labels.dart';
import '../filter_pill.dart';
import 'form_fields.dart';
import 'sheet_widgets.dart';

/// Record which brand the patient actually bought for a prescribed medicine.
/// The prescription itself is never changed, and nothing is compared or approved here:
/// this only remembers what the doctor prescribed and what the patient bought.
/// Returns the new brand state.
Future<BrandState?> showChangeBrandSheet(BuildContext context, {required int medicineId}) {
  return showDoseCareSheet<BrandState>(context, (_) => _ChangeBrandSheet(medicineId: medicineId));
}

class _ChangeBrandSheet extends StatefulWidget {
  final int medicineId;
  const _ChangeBrandSheet({required this.medicineId});

  @override
  State<_ChangeBrandSheet> createState() => _ChangeBrandSheetState();
}

class _ChangeBrandSheetState extends State<_ChangeBrandSheet> {
  final _service = DrugService();
  final _name = TextEditingController();
  final _strength = TextEditingController();
  final _quantity = TextEditingController();
  final _note = TextEditingController();
  Timer? _debounce;

  BrandState? _state;
  List<BrandHistoryItem> _history = const [];
  List<DrugBrand> _suggestions = const [];
  int? _pickedBrandId; // a brand picked from the medicine list, only to fill in its name
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    for (final c in [_name, _strength, _quantity, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final state = await _service.brandState(widget.medicineId);
      final history = await _service.brandHistory(widget.medicineId);
      if (!mounted) return;
      setState(() {
        _state = state;
        _history = history;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  void _onNameChanged(String value) {
    _pickedBrandId = null; // typing again means it is no longer a list pick
    _debounce?.cancel();
    if (value.trim().length < 2) {
      setState(() => _suggestions = const []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      try {
        final found = await _service.search(value.trim(), limit: 6);
        if (mounted && _name.text.trim() == value.trim()) setState(() => _suggestions = found);
      } on ApiException {
        // suggestions are optional
      }
    });
  }

  void _pick(DrugBrand brand) {
    setState(() {
      _name.text = brand.brandName;
      _strength.text = brand.strengthLabel ?? _strength.text;
      _pickedBrandId = brand.id;
      _suggestions = const [];
    });
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter the brand you bought.');
      return;
    }
    final qtyText = _quantity.text.trim();
    final qty = qtyText.isEmpty ? null : double.tryParse(qtyText);
    if (qtyText.isNotEmpty && (qty == null || qty <= 0)) {
      setState(() => _error = 'Enter how many you bought as a number greater than 0, or leave it empty.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final result = await _service.changePurchasedBrand(
        widget.medicineId,
        brandId: _pickedBrandId,
        brandName: name,
        strength: _strength.text,
        quantity: qty,
        note: _note.text,
        today: DateTime.now(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _eventLabel(String event) => switch (event) {
        'prescribed' => 'Prescribed',
        'purchased' => 'Bought',
        _ => 'Changed to',
      };

  @override
  Widget build(BuildContext context) {
    final state = _state;
    return SheetScaffold(
      title: 'Different brand?',
      subtitle: 'Your prescription stays exactly as the doctor wrote it. This only records which brand you bought. '
          'Reminders and notifications will use that brand.',
      child: _loading
          ? const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
          : state == null
              ? Text(_error ?? 'This medicine could not be loaded.', style: AppTextStyles.errorText)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Doctor prescribed: ${state.prescribedLabel}', style: AppTextStyles.interText(size: 13.5, color: AppColors.olive)),
                    if (state.purchasedLabel != null)
                      Text('Currently taking: ${state.purchasedLabel}',
                          style: AppTextStyles.interText(size: 13.5, color: AppColors.plum, weight: FontWeight.w600)),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _name,
                      onChanged: _onNameChanged,
                      decoration: sheetFieldDecoration('Brand you bought'),
                    ),
                    if (_suggestions.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final b in _suggestions)
                            FilterPill(
                              label: [b.brandName, if (b.strengthLabel != null) b.strengthLabel!].join(' '),
                              selected: false,
                              onTap: () => _pick(b),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextField(controller: _strength, decoration: sheetFieldDecoration('Strength (optional)')),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _quantity,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: sheetFieldDecoration('How many did you buy? (optional)'),
                    ),
                    const SizedBox(height: 12),
                    TextField(controller: _note, decoration: sheetFieldDecoration('Note (optional)')),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Text(_error!, style: AppTextStyles.errorText),
                    ],
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _saving ? null : _save,
                        child: _saving
                            ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Text('Save the brand I bought'),
                      ),
                    ),
                    if (_history.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Text('History', style: AppTextStyles.jakarta(size: 15, color: AppColors.plum)),
                      for (final h in _history)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            '${_eventLabel(h.event)} ${[h.brandName, if (h.strength != null) h.strength!].join(' ')}'
                            '${h.createdAt != null ? ' • ${DateLabels.shortDate(h.createdAt!)}' : ''}',
                            style: AppTextStyles.interText(size: 12.5),
                          ),
                        ),
                    ],
                  ],
                ),
    );
  }
}
