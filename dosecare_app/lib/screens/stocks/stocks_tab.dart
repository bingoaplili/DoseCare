import 'package:flutter/material.dart';

import '../../models/stock_models.dart';
import '../../state/care_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/dashboard/dashboard_card.dart';
import '../../widgets/empty_state_card.dart';
import '../../widgets/tab_page.dart';
import '../prescriptions/prescription_entry_screen.dart';
import 'stock_detail_screen.dart';

/// Colour and label for a stock status chip.
Color stockStatusColor(StockRecord s) {
  if (!s.hasStock) return AppColors.mutedText;
  if (s.level == StockLevel.out) return AppColors.error;
  if (s.level == StockLevel.low || s.refillDue) return AppColors.warning;
  return AppColors.success;
}

/// Rx Stocks tab (Week 6): quantities, low-stock warnings and refill predictions.
class StocksTab extends StatelessWidget {
  final CareController care;
  const StocksTab({super.key, required this.care});

  void _openDetail(BuildContext context, StockRecord s) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => StockDetailScreen(care: care, medicineId: s.medicineId)),
    );
  }

  void _addPrescription(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PrescriptionEntryScreen(care: care)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: care,
      builder: (context, _) {
        final stocks = care.stocks;
        final attention = care.needsAttentionCount;

        return TabPage(
          title: 'Rx Stocks',
          subtitle: stocks.isEmpty
              ? 'Track quantities and refills'
              : attention == 0
                  ? 'Your stock looks good'
                  : '$attention ${attention == 1 ? 'medicine needs' : 'medicines need'} attention',
          children: [
            if (!care.hasLoaded && care.isLoading)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (!care.hasLoaded && care.errorMessage != null)
              EmptyStateCard(
                icon: Icons.cloud_off_rounded,
                title: "We couldn't load your stock",
                message: care.errorMessage!,
                actionLabel: 'Try again',
                actionIcon: Icons.refresh_rounded,
                onAction: care.refresh,
              )
            else if (stocks.isEmpty)
              EmptyStateCard(
                icon: Icons.inventory_2_outlined,
                title: 'No stock to track yet',
                message: 'Add a prescription and its medicines appear here, so you can track '
                    'quantities and get refill reminders.',
                actionLabel: 'Add Prescription',
                onAction: () => _addPrescription(context),
              )
            else
              for (final s in stocks) ...[
                _StockCard(record: s, onTap: () => _openDetail(context, s)),
                const SizedBox(height: 10),
              ],
          ],
        );
      },
    );
  }
}

class _StockCard extends StatelessWidget {
  final StockRecord record;
  final VoidCallback onTap;
  const _StockCard({required this.record, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = record;
    final color = stockStatusColor(s);
    return DashboardCard(
      radius: 26,
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: AppColors.popcornDeep, borderRadius: BorderRadius.circular(16)),
                child: Icon(s.form.icon, color: AppColors.plum, size: 23),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.medicineName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.jakarta(size: 16, color: AppColors.plum)),
                    if (s.brandNote != null) Text(s.brandNote!, style: AppTextStyles.interText(size: 12.5, color: AppColors.olive)),
                    Text(s.hasStock ? s.quantityLabel : 'Tap to set up stock',
                        style: AppTextStyles.interText(size: 13.5, color: AppColors.inkPlum)),
                    if (s.hasStock)
                      Text(s.lastsLabel, style: AppTextStyles.interText(size: 12.5)),
                    if (s.snoozed && s.snoozedUntil != null)
                      Text('Reminder snoozed', style: AppTextStyles.interText(size: 12.5, color: AppColors.olive)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Color.alphaBlend(color.withAlpha(36), AppColors.card),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  s.statusLabel,
                  style: AppTextStyles.small.copyWith(color: color, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
