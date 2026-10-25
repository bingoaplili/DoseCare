import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/medication_models.dart';
import '../../models/stock_models.dart';
import '../../services/api_service.dart';
import '../../services/stock_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_labels.dart';
import '../filter_pill.dart';
import 'sheet_widgets.dart';

double? _parseNumber(String text) => double.tryParse(text.trim().replaceAll(',', '.'));

/// Set up stock for the first time, or correct the quantity and alert
/// settings. Returns true if saved.
Future<bool?> showStockFormSheet(
  BuildContext context, {
  required StockRecord record,
  required StockService service,
}) {
  return showDoseCareSheet<bool>(context, (_) => _StockForm(record: record, service: service));
}

class _StockForm extends StatefulWidget {
  final StockRecord record;
  final StockService service;
  const _StockForm({required this.record, required this.service});

  @override
  State<_StockForm> createState() => _StockFormState();
}

class _StockFormState extends State<_StockForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _quantity;
  late final TextEditingController _threshold;
  late final TextEditingController _remindDays;
  late StockUnit _unit;
  DateTime? _expiry;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final r = widget.record;
    _quantity = TextEditingController(text: r.hasStock ? formatAmount(r.quantity ?? 0) : '');
    _threshold = TextEditingController(text: formatAmount(r.lowStockThreshold ?? 5));
    _remindDays = TextEditingController(text: r.remindBeforeDays.toString());
    _unit = r.unit;
    _expiry = r.expiryDate;
  }

  @override
  void dispose() {
    _quantity.dispose();
    _threshold.dispose();
    _remindDays.dispose();
    super.dispose();
  }

  Future<void> _pickExpiry() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiry ?? now.add(const Duration(days: 180)),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 15),
    );
    if (picked != null && mounted) setState(() => _expiry = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.saveStock(
        widget.record.medicineId,
        StockDraft(
          quantity: _parseNumber(_quantity.text) ?? 0,
          unit: _unit,
          lowStockThreshold: _parseNumber(_threshold.text) ?? 5,
          remindBeforeDays: int.tryParse(_remindDays.text.trim()) ?? 3,
          expiryDate: _expiry,
        ),
        DateTime.now(),
      );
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
    final r = widget.record;
    return SheetScaffold(
      title: r.hasStock ? 'Update stock' : 'Set up stock',
      subtitle: r.medicineName,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: _quantity,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Quantity you have now').copyWith(suffixText: _unit.plural),
              validator: (v) {
                final n = _parseNumber(v ?? '');
                if (n == null || n < 0) return 'Please enter a quantity, for example 30.';
                if (n > 100000) return 'Please enter a smaller quantity.';
                return null;
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final u in StockUnit.values)
                  FilterPill(label: u.plural, selected: _unit == u, onTap: () => setState(() => _unit = u)),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _threshold,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Warn me when stock falls to', hint: 'e.g. 5')
                  .copyWith(suffixText: _unit.plural),
              validator: (v) {
                final n = _parseNumber(v ?? '');
                if (n == null || n < 0) return 'Please enter a number, for example 5.';
                if (n > 100000) return 'Please enter a smaller number.';
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _remindDays,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: sheetFieldDecoration('Remind me this many days before it runs out')
                  .copyWith(suffixText: 'days'),
              validator: (v) {
                final n = int.tryParse((v ?? '').trim());
                if (n == null || n < 0 || n > 60) return 'Please enter between 0 and 60 days.';
                return null;
              },
            ),
            const SizedBox(height: 14),
            InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: _pickExpiry,
              child: InputDecorator(
                decoration: sheetFieldDecoration('Expiry date (optional)').copyWith(
                  suffixIcon: _expiry == null
                      ? const Icon(Icons.calendar_today_outlined, size: 18, color: AppColors.mutedText)
                      : IconButton(
                          tooltip: 'Clear date',
                          icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.mutedText),
                          onPressed: () => setState(() => _expiry = null),
                        ),
                ),
                child: Text(
                  _expiry == null ? 'Not set' : DateLabels.shortDate(_expiry!),
                  style: AppTextStyles.interText(size: 15, color: AppColors.inkPlum),
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: AppTextStyles.errorText),
            ],
            const SizedBox(height: 18),
            SheetPrimaryButton(
              label: _saving ? 'Saving...' : 'Save stock',
              onPressed: _saving ? () {} : _save,
            ),
          ],
        ),
      ),
    );
  }
}

/// Add newly bought medicine to the stock. Returns true if saved.
Future<bool?> showRefillSheet(
  BuildContext context, {
  required StockRecord record,
  required StockService service,
}) {
  return showDoseCareSheet<bool>(context, (_) => _RefillForm(record: record, service: service));
}

class _RefillForm extends StatefulWidget {
  final StockRecord record;
  final StockService service;
  const _RefillForm({required this.record, required this.service});

  @override
  State<_RefillForm> createState() => _RefillFormState();
}

class _RefillFormState extends State<_RefillForm> {
  final _formKey = GlobalKey<FormState>();
  final _quantity = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.refill(
        widget.record.medicineId,
        _parseNumber(_quantity.text) ?? 0,
        DateTime.now(),
      );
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
    final r = widget.record;
    return SheetScaffold(
      title: 'Add refill',
      subtitle: '${r.medicineName} — now ${r.quantityLabel}',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: _quantity,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: sheetFieldDecoration('Quantity added').copyWith(suffixText: r.unit.plural),
              validator: (v) {
                final n = _parseNumber(v ?? '');
                if (n == null || n <= 0) return 'Please enter how many you added.';
                if (n > 100000) return 'Please enter a smaller quantity.';
                return null;
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: AppTextStyles.errorText),
            ],
            const SizedBox(height: 18),
            SheetPrimaryButton(
              label: _saving ? 'Saving...' : 'Add to stock',
              onPressed: _saving ? () {} : _save,
            ),
          ],
        ),
      ),
    );
  }
}

/// Choose how long to hide a refill reminder. Returns the days, or null.
Future<int?> showSnoozeSheet(BuildContext context) {
  return showDoseCareSheet<int>(context, (ctx) {
    return SheetScaffold(
      title: 'Snooze reminder',
      subtitle: 'Hide this refill reminder for a while. A refill ends the snooze.',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final days in const [1, 3, 7])
            FilterPill(
              label: days == 1 ? '1 day' : '$days days',
              selected: false,
              onTap: () => Navigator.of(ctx).pop(days),
            ),
        ],
      ),
    );
  });
}
