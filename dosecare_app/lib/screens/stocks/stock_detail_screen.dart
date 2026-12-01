import 'package:flutter/material.dart';
import '../../widgets/sheets/change_brand_sheet.dart';
import '../../widgets/app_background.dart';

import '../../models/stock_models.dart';
import '../../services/api_service.dart';
import '../../services/stock_service.dart';
import '../../state/care_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_labels.dart';
import '../../widgets/dashboard/dashboard_card.dart';
import '../../widgets/sheets/stock_sheets.dart';
import 'stocks_tab.dart';

/// Details for one medicine's stock: prediction, refill reminder, actions
/// (set up / update, refill, snooze) and stock history.
class StockDetailScreen extends StatefulWidget {
  final CareController care;
  final int medicineId;
  const StockDetailScreen({super.key, required this.care, required this.medicineId});

  @override
  State<StockDetailScreen> createState() => _StockDetailScreenState();
}

class _StockDetailScreenState extends State<StockDetailScreen> {
  final _service = StockService();
  List<StockMovementRecord> _history = [];
  bool _historyLoading = true;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  StockRecord? get _record {
    for (final s in widget.care.stocks) {
      if (s.medicineId == widget.medicineId) return s;
    }
    return null;
  }

  Future<void> _loadHistory() async {
    try {
      final items = await _service.history(widget.medicineId);
      if (mounted) setState(() => _history = items);
    } on ApiException {
      // The history is a nice-to-have; the rest of the screen still works.
    } finally {
      if (mounted) setState(() => _historyLoading = false);
    }
  }

  Future<void> _afterChange(String message) async {
    await widget.care.refresh();
    await _loadHistory();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _setUp(StockRecord r) async {
    final saved = await showStockFormSheet(context, record: r, service: _service);
    if (saved == true) await _afterChange('Stock saved.');
  }

  Future<void> _refill(StockRecord r) async {
    final saved = await showRefillSheet(context, record: r, service: _service);
    if (saved == true) await _afterChange('Refill added to your stock.');
  }

  Future<void> _snooze(StockRecord r) async {
    final days = await showSnoozeSheet(context);
    if (days == null || !mounted) return;
    try {
      await _service.snooze(r.medicineId, days, DateTime.now());
      await _afterChange(days == 1 ? 'Reminder snoozed for 1 day.' : 'Reminder snoozed for $days days.');
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message), backgroundColor: AppColors.error));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.care,
      builder: (context, _) {
        final r = _record;
        return AppScaffold(variant: 1,
          appBar: AppBar(
        backgroundColor: Colors.transparent,
            title: Text(r?.medicineName ?? 'Stock', style: AppTextStyles.sectionHeading),
          ),
          body: r == null
              ? const Center(child: Text('This medicine is no longer active.'))
              : Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                      children: [
                        _summary(r),
                        const SizedBox(height: 12),
                        _brandCard(r),
                        const SizedBox(height: 16),
                        ..._actions(r),
                        const SizedBox(height: 24),
                        Text('Stock history',
                            style: AppTextStyles.jakarta(size: 16, weight: FontWeight.w700, color: AppColors.plum)),
                        const SizedBox(height: 10),
                        _historyList(r),
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 4, child: Text(label, style: AppTextStyles.interText(size: 13.5))),
            Expanded(
              flex: 5,
              child: Text(value,
                  textAlign: TextAlign.right,
                  style: AppTextStyles.jakarta(size: 13.5, color: AppColors.inkPlum)),
            ),
          ],
        ),
      );

  /// The brand actually bought, with the prescription kept visible (Week 11).
  Widget _brandCard(StockRecord r) {
    return DashboardCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          const Icon(Icons.local_pharmacy_outlined, color: AppColors.cerulean),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Brand: ${r.medicineName}${r.strength == null || r.strength!.isEmpty ? '' : ' ${r.strength}'}',
                    style: AppTextStyles.jakarta(size: 14.5, color: AppColors.plum)),
                Text(r.brandNote ?? 'Prescribed as ${r.prescribedLabel}', style: AppTextStyles.interText(size: 12.5)),
              ],
            ),
          ),
          TextButton(
            onPressed: () async {
              final result = await showChangeBrandSheet(context, medicineId: r.medicineId);
              if (result != null) await widget.care.refresh();
            },
            child: const Text('Change'),
          ),
        ],
      ),
    );
  }

  Widget _summary(StockRecord r) {
    final color = stockStatusColor(r);
    return DashboardCard(
      radius: 28,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(r.detailLine, style: AppTextStyles.interText(size: 13.5))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Color.alphaBlend(color.withAlpha(36), AppColors.card),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(r.statusLabel,
                    style: AppTextStyles.small.copyWith(color: color, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            r.hasStock ? r.quantityLabel : 'No stock entered yet',
            style: AppTextStyles.jakarta(size: 28, weight: FontWeight.w700, color: AppColors.plum),
          ),
          const SizedBox(height: 4),
          Text(r.lastsLabel, style: AppTextStyles.interText(size: 14, color: AppColors.inkPlum)),
          if (r.needsAttention) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: AppColors.popcorn, borderRadius: BorderRadius.circular(16)),
              child: Text(
                r.level == StockLevel.out
                    ? 'This medicine is out of stock. Time to refill.'
                    : 'Time to arrange a refill so you do not run out.',
                style: AppTextStyles.bodyEmphasis.copyWith(color: AppColors.plum, fontSize: 14),
              ),
            ),
          ],
          if (r.hasStock) ...[
            const SizedBox(height: 8),
            _row('Dose', r.doseLabel),
            _row('Doses per day', '${r.dosesPerDay}'),
            if (r.runoutDate != null) _row('Runs out on', DateLabels.shortDate(r.runoutDate!)),
            if (r.reminderDate != null && !r.courseCovered)
              _row('Refill reminder from', DateLabels.shortDate(r.reminderDate!)),
            _row('Remind me', '${r.remindBeforeDays} days before'),
            _row('Low-stock warning at', formatThreshold(r)),
            if (r.expiryDate != null) _row('Expires', DateLabels.shortDate(r.expiryDate!)),
            if (r.snoozed && r.snoozedUntil != null)
              _row('Reminder snoozed until', DateLabels.shortDate(r.snoozedUntil!)),
          ],
        ],
      ),
    );
  }

  String formatThreshold(StockRecord r) => r.unit.phrase(r.lowStockThreshold ?? 5);

  List<Widget> _actions(StockRecord r) {
    final primary = ElevatedButton.styleFrom(
      backgroundColor: AppColors.plum,
      foregroundColor: AppColors.card,
      minimumSize: const Size.fromHeight(52),
      shape: const StadiumBorder(),
      elevation: 0,
      textStyle: AppTextStyles.jakarta(size: 15),
    );
    final secondary = OutlinedButton.styleFrom(
      foregroundColor: AppColors.plum,
      side: const BorderSide(color: AppColors.hairline),
      minimumSize: const Size.fromHeight(50),
      shape: const StadiumBorder(),
    );

    if (!r.hasStock) {
      return [
        ElevatedButton(onPressed: () => _setUp(r), style: primary, child: const Text('Set up stock')),
      ];
    }
    return [
      ElevatedButton(onPressed: () => _refill(r), style: primary, child: const Text('Add refill')),
      const SizedBox(height: 10),
      OutlinedButton(onPressed: () => _setUp(r), style: secondary, child: const Text('Update stock')),
      if (r.needsAttention) ...[
        const SizedBox(height: 10),
        OutlinedButton(onPressed: () => _snooze(r), style: secondary, child: const Text('Snooze reminder')),
      ],
    ];
  }

  Widget _historyList(StockRecord r) {
    if (_historyLoading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_history.isEmpty) {
      return Text('Changes to your stock will be listed here.', style: AppTextStyles.interText(size: 13.5));
    }
    return Column(
      children: [
        for (final m in _history)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.hairline),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(m.reasonLabel, style: AppTextStyles.jakarta(size: 14, color: AppColors.plum)),
                      if (m.createdAt != null)
                        Text(
                          '${DateLabels.shortDate(m.createdAt!)} · ${DateLabels.clock12(m.createdAt!.hour, m.createdAt!.minute)}',
                          style: AppTextStyles.interText(size: 12.5),
                        ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${m.change >= 0 ? '+' : '−'}${formatAmountShort(m.change.abs())}',
                      style: AppTextStyles.jakarta(
                        size: 14,
                        color: m.change >= 0 ? AppColors.success : AppColors.error,
                      ),
                    ),
                    Text('left: ${formatAmountShort(m.quantityAfter)}', style: AppTextStyles.interText(size: 12.5)),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Same as formatAmount, kept local so this file needs one import fewer.
String formatAmountShort(double value) {
  final fixed = value.toStringAsFixed(2);
  return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
}
