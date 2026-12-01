import 'package:flutter/material.dart';

import '../../models/medication_models.dart';
import '../../services/api_service.dart';
import '../../services/medication_service.dart';
import '../../state/care_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/dashboard/dashboard_card.dart';
import '../../widgets/empty_state_card.dart';
import '../../widgets/filter_pill.dart';
import '../../widgets/tab_page.dart';
import '../prescriptions/prescription_entry_screen.dart';

enum _RxFilter {
  active('Active', 'active'),
  drafts('Drafts', 'draft'),
  completed('Completed', 'completed');

  final String label;
  final String status;
  const _RxFilter(this.label, this.status);
}

/// Medicines tab (Week 5): prescriptions and their medicines with the
/// generated Morning / Afternoon / Night schedules.
class MedicinesTab extends StatefulWidget {
  final CareController care;
  const MedicinesTab({super.key, required this.care});

  @override
  State<MedicinesTab> createState() => _MedicinesTabState();
}

class _MedicinesTabState extends State<MedicinesTab> {
  final _service = MedicationService();
  _RxFilter _filter = _RxFilter.active;

  void _add() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PrescriptionEntryScreen(care: widget.care)),
    );
  }

  void _toast(String text, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), backgroundColor: error ? AppColors.error : null));
  }

  Future<void> _changeStatus(PrescriptionRecord rx, String status, String message) async {
    try {
      await _service.setStatus(rx.id, status);
      await widget.care.refresh();
      if (mounted) _toast(message);
    } on ApiException catch (e) {
      if (mounted) _toast(e.message, error: true);
    }
  }

  Future<void> _delete(PrescriptionRecord rx) async {
    final count = rx.medicines.length;
    final confirmed = await confirmRemoval(
      context,
      title: 'Delete prescription?',
      message: 'This removes the prescription, its $count ${count == 1 ? 'medicine' : 'medicines'}, '
          'their schedules and stock records.',
      confirmLabel: 'Delete',
    );
    if (!confirmed || !mounted) return;
    try {
      await _service.deletePrescription(rx.id);
      await widget.care.refresh();
      if (mounted) _toast('The prescription has been deleted.');
    } on ApiException catch (e) {
      if (mounted) _toast(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.care,
      builder: (context, _) {
        final care = widget.care;
        final shown = care.prescriptions.where((p) => p.status == _filter.status).toList();
        final activeCount = care.prescriptions
            .where((p) => p.isActive)
            .fold<int>(0, (sum, p) => sum + p.medicines.length);

        return TabPage(
          title: 'Medicines',
          subtitle: activeCount == 0
              ? 'Your prescriptions and schedules'
              : '$activeCount active ${activeCount == 1 ? 'medicine' : 'medicines'}',
          trailing: HeaderAddButton(onTap: _add, tooltip: 'Add prescription'),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in _RxFilter.values)
                  FilterPill(label: f.label, selected: _filter == f, onTap: () => setState(() => _filter = f)),
              ],
            ),
            const SizedBox(height: 18),
            if (!care.hasLoaded && care.isLoading)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (!care.hasLoaded && care.errorMessage != null)
              EmptyStateCard(
                icon: Icons.cloud_off_rounded,
                title: "We couldn't load your medicines",
                message: care.errorMessage!,
                actionLabel: 'Try again',
                actionIcon: Icons.refresh_rounded,
                onAction: care.refresh,
              )
            else if (shown.isEmpty)
              _emptyFor(_filter)
            else
              for (final rx in shown) ..._prescriptionGroup(rx),
          ],
        );
      },
    );
  }

  Widget _emptyFor(_RxFilter filter) {
    switch (filter) {
      case _RxFilter.active:
        return EmptyStateCard(
          icon: Icons.medication_liquid_rounded,
          title: 'No active medicines',
          message: 'Add a prescription and DoseCare builds your daily schedule automatically.',
          actionLabel: 'Add Prescription',
          onAction: _add,
        );
      case _RxFilter.drafts:
        return const EmptyStateCard(
          compact: true,
          icon: Icons.edit_note_rounded,
          title: 'No drafts',
          message: 'Prescriptions saved as drafts appear here until you activate them.',
        );
      case _RxFilter.completed:
        return const EmptyStateCard(
          compact: true,
          icon: Icons.task_alt_rounded,
          title: 'Nothing completed yet',
          message: 'Finished prescriptions are kept here.',
        );
    }
  }

  List<Widget> _prescriptionGroup(PrescriptionRecord rx) {
    return [
      Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(rx.title, style: AppTextStyles.jakarta(size: 15, color: AppColors.plum)),
                  Text(rx.subtitle, style: AppTextStyles.interText(size: 12.5)),
                ],
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Prescription options',
              color: AppColors.card,
              icon: const Icon(Icons.more_vert_rounded, color: AppColors.mutedText),
              onSelected: (value) {
                switch (value) {
                  case 'activate':
                    _changeStatus(rx, 'active', 'The prescription is now active.');
                    break;
                  case 'complete':
                    _changeStatus(rx, 'completed', 'The prescription is marked as completed.');
                    break;
                  case 'delete':
                    _delete(rx);
                    break;
                }
              },
              itemBuilder: (_) => [
                if (rx.isDraft) const PopupMenuItem(value: 'activate', child: Text('Activate')),
                if (rx.isActive) const PopupMenuItem(value: 'complete', child: Text('Mark as completed')),
                if (rx.isCompleted) const PopupMenuItem(value: 'activate', child: Text('Reactivate')),
                const PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
          ],
        ),
      ),
      if (rx.isDraft)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            'Draft — no reminders until you activate it.',
            style: AppTextStyles.interText(size: 12.5, color: AppColors.warning),
          ),
        ),
      for (final m in rx.medicines) ...[
        _MedicineCard(medicine: m),
        const SizedBox(height: 10),
      ],
      const SizedBox(height: 10),
    ];
  }
}

class _MedicineCard extends StatelessWidget {
  final MedicineRecord medicine;
  const _MedicineCard({required this.medicine});

  @override
  Widget build(BuildContext context) {
    final m = medicine;
    return DashboardCard(
      radius: 26,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: AppColors.popcornDeep, borderRadius: BorderRadius.circular(16)),
                child: Icon(m.form.icon, color: AppColors.plum, size: 23),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(m.brandChanged ? (m.purchasedBrandName ?? m.name) : m.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.jakarta(size: 16, color: AppColors.plum)),
                    Text('${m.detailLine} • ${m.doseLabel}', style: AppTextStyles.interText(size: 13)),
                    if (m.brandChanged) ...[
                      Text('Purchased medicine: ${m.takingLabel}',
                          style: AppTextStyles.interText(size: 13, color: AppColors.plum, weight: FontWeight.w600)),
                      Text('Doctor prescribed: ${m.prescribedLabel}', style: AppTextStyles.interText(size: 12.5, color: AppColors.olive)),
                    ],
                    if (m.genericName != null && m.genericName!.isNotEmpty)
                      Text('Generic: ${m.genericName}', style: AppTextStyles.interText(size: 12.5, color: AppColors.olive)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final s in m.schedules)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Icon(s.slot.icon, size: 18, color: AppColors.cerulean),
                  const SizedBox(width: 8),
                  Text('${s.slot.label} · ${s.timeLabel}',
                      style: AppTextStyles.jakarta(size: 13.5, color: AppColors.inkPlum)),
                  if (s.food != FoodInstruction.noPreference) ...[
                    const SizedBox(width: 8),
                    Text(s.food.label, style: AppTextStyles.interText(size: 12.5, color: AppColors.olive)),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 4),
          Text('${m.repeatLabel} • ${m.courseLabel}', style: AppTextStyles.interText(size: 12.5)),
          if (m.notes != null && m.notes!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(m.notes!, style: AppTextStyles.interText(size: 12.5, color: AppColors.olive)),
          ],
        ],
      ),
    );
  }
}
