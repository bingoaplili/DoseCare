import 'package:flutter/material.dart';
import '../../models/care_models.dart';
import '../../state/care_store.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/dashboard/dashboard_card.dart';
import '../../widgets/empty_state_card.dart';
import '../../widgets/filter_pill.dart';
import '../../widgets/sheets/add_medicine_sheet.dart';
import '../../widgets/tab_page.dart';
import '../../widgets/confirm_dialog.dart';

/// Medicines tab: search, form filters, and the user's medicine list.
class MedicinesScreen extends StatefulWidget {
  final CareStore store;
  const MedicinesScreen({super.key, required this.store});

  @override
  State<MedicinesScreen> createState() => _MedicinesScreenState();
}

class _MedicinesScreenState extends State<MedicinesScreen> {
  final _search = TextEditingController();
  MedicineForm? _filter; // null = All

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _add() => showAddMedicineSheet(context, widget.store);

  Future<void> _confirmRemove(Medicine m) async {
    final confirmed = await confirmRemoval(
      context,
      title: 'Remove medicine?',
      message: '${m.name} will be removed from your medicines.',
    );
    if (!confirmed || !mounted) return;
    widget.store.removeMedicine(m.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('${m.name} has been removed.')));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final all = widget.store.medicines;
        final query = _search.text.trim().toLowerCase();
        final shown = all.where((m) {
          final matchesForm = _filter == null || m.form == _filter;
          final matchesQuery = query.isEmpty || m.name.toLowerCase().contains(query);
          return matchesForm && matchesQuery;
        }).toList();

        return TabPage(
          title: 'Medicines',
          subtitle: all.isEmpty
              ? 'Your personal medicine cabinet'
              : '${all.length} ${all.length == 1 ? 'medicine' : 'medicines'} in your cabinet',
          trailing: HeaderAddButton(onTap: _add, tooltip: 'Add medicine'),
          children: [
            _searchField(),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilterPill(label: 'All', selected: _filter == null, onTap: () => setState(() => _filter = null)),
                for (final f in MedicineForm.values)
                  FilterPill(label: f.label, selected: _filter == f, onTap: () => setState(() => _filter = f)),
              ],
            ),
            const SizedBox(height: 18),
            if (all.isEmpty)
              EmptyStateCard(
                icon: Icons.medication_liquid_rounded,
                title: 'Your cabinet is empty',
                message: 'Add the medicines you take to keep their details together in one place.',
                actionLabel: 'Add Medicine',
                onAction: _add,
              )
            else if (shown.isEmpty)
              const EmptyStateCard(
                compact: true,
                icon: Icons.search_off_rounded,
                title: 'No matching medicines',
                message: 'Try a different name or choose another filter.',
              )
            else
              for (final m in shown) ...[
                _MedicineCard(medicine: m, onRemove: () => _confirmRemove(m)),
                const SizedBox(height: 10),
              ],
          ],
        );
      },
    );
  }

  Widget _searchField() {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide(color: c, width: w),
        );
    return TextField(
      controller: _search,
      onChanged: (_) => setState(() {}),
      textInputAction: TextInputAction.search,
      style: AppTextStyles.interText(size: 15, color: AppColors.inkPlum),
      decoration: InputDecoration(
        hintText: 'Search medicines',
        hintStyle: AppTextStyles.interText(size: 15, color: AppColors.disabledText),
        prefixIcon: const Icon(Icons.search_rounded, color: AppColors.mutedText),
        suffixIcon: _search.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close_rounded, color: AppColors.mutedText),
                onPressed: () => setState(_search.clear),
              ),
        filled: true,
        fillColor: AppColors.card,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: border(AppColors.hairline),
        enabledBorder: border(AppColors.hairline),
        focusedBorder: border(AppColors.plum, 1.5),
      ),
    );
  }
}

class _MedicineCard extends StatelessWidget {
  final Medicine medicine;
  final VoidCallback onRemove;
  const _MedicineCard({required this.medicine, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final detail = [medicine.strength, medicine.form.label].where((s) => s.isNotEmpty).join(' • ');
    return DashboardCard(
      radius: 26,
      padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: AppColors.popcornDeep, borderRadius: BorderRadius.circular(16)),
            child: Icon(medicine.form.icon, color: AppColors.plum, size: 23),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(medicine.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.jakarta(size: 16, color: AppColors.plum)),
                Text(detail, style: AppTextStyles.interText(size: 13)),
                if (medicine.instructions.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(medicine.instructions,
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
