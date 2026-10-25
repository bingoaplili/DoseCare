import 'package:flutter/material.dart';
import '../../models/care_models.dart';
import '../../state/care_store.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_labels.dart';
import '../../widgets/dashboard/dashboard_card.dart';
import '../../widgets/empty_state_card.dart';
import '../../widgets/sheets/add_prescription_sheet.dart';
import '../../widgets/tab_page.dart';
import '../../widgets/confirm_dialog.dart';

/// Rx Docs tab: prescriptions grouped by month of issue.
class RxDocsScreen extends StatelessWidget {
  final CareStore store;
  const RxDocsScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    void add() => showAddPrescriptionSheet(context, store);

    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final items = store.prescriptions; // newest first

        final groups = <DateTime, List<Prescription>>{};
        for (final p in items) {
          groups.putIfAbsent(DateTime(p.issueDate.year, p.issueDate.month), () => []).add(p);
        }

        return TabPage(
          title: 'Rx Docs',
          subtitle: 'Your prescription records, organized by date',
          trailing: HeaderAddButton(onTap: add, tooltip: 'Add prescription'),
          children: items.isEmpty
              ? [
                  EmptyStateCard(
                    icon: Icons.description_outlined,
                    title: 'No prescriptions yet',
                    message: 'Add your prescriptions to keep them organized by date, with the doctor and notes alongside.',
                    actionLabel: 'Add Prescription',
                    onAction: add,
                  ),
                ]
              : [
                  for (final g in groups.entries) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10, top: 4),
                      child: Text(DateLabels.monthYear(g.key).toUpperCase(),
                          style: AppTextStyles.jakarta(
                              size: 11, weight: FontWeight.w700, color: AppColors.olive, letterSpacing: 0.9)),
                    ),
                    for (final p in g.value) ...[
                      _PrescriptionCard(prescription: p, onRemove: () => _confirmRemove(context, store, p)),
                      const SizedBox(height: 10),
                    ],
                    const SizedBox(height: 6),
                  ],
                ],
        );
      },
    );
  }
}

Future<void> _confirmRemove(BuildContext context, CareStore store, Prescription p) async {
  final confirmed = await confirmRemoval(
    context,
    title: 'Remove prescription?',
    message: '"${p.title}" will be removed from your prescriptions.',
  );
  if (!confirmed || !context.mounted) return;
  store.removePrescription(p.id);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(content: Text('The prescription has been removed.')));
}

class _PrescriptionCard extends StatelessWidget {
  final Prescription prescription;
  final VoidCallback onRemove;
  const _PrescriptionCard({required this.prescription, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final p = prescription;
    return DashboardCard(
      radius: 26,
      padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: AppColors.popcornDeep, borderRadius: BorderRadius.circular(16)),
            child: const Icon(Icons.description_outlined, color: AppColors.plum, size: 23),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.jakarta(size: 16, color: AppColors.plum)),
                Text(
                  [if (p.doctor.isNotEmpty) p.doctor, DateLabels.shortDate(p.issueDate)].join(' • '),
                  style: AppTextStyles.interText(size: 13),
                ),
                if (p.notes.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(p.notes,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.interText(size: 12.5, color: AppColors.olive)),
                ],
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'More',
            color: AppColors.card,
            icon: const Icon(Icons.more_vert_rounded, color: AppColors.mutedText),
            onSelected: (_) => onRemove(),
            itemBuilder: (_) => const [PopupMenuItem(value: 'remove', child: Text('Remove'))],
          ),
        ],
      ),
    );
  }
}
