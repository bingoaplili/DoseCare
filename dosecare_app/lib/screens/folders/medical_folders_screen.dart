import 'package:flutter/material.dart';

import '../../models/records_models.dart';
import '../../services/api_service.dart';
import '../../services/records_service.dart';
import '../../state/care_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/app_copy.dart';
import '../../utils/toast.dart';
import '../../widgets/app_search_field.dart';
import '../../widgets/async_blocks.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/dashboard/dashboard_card.dart';
import '../../widgets/empty_state_card.dart';
import '../../widgets/filter_pill.dart';
import '../../widgets/sheets/field_form_sheet.dart';
import '../../widgets/sub_page.dart';
import 'folder_detail_screen.dart';

/// Week 10A: medical field folders (Cardiology, Dermatology, ...), each
/// showing how many related records it holds.
class MedicalFoldersScreen extends StatefulWidget {
  final CareController care;
  const MedicalFoldersScreen({super.key, required this.care});

  @override
  State<MedicalFoldersScreen> createState() => _MedicalFoldersScreenState();
}

class _MedicalFoldersScreenState extends State<MedicalFoldersScreen> {
  final _service = RecordsService();
  final _search = TextEditingController();

  List<FolderSummary> _folders = const [];
  bool _loading = true;
  String? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _folders.isEmpty;
      _error = null;
    });
    try {
      final folders = await _service.folders();
      if (mounted) setState(() => _folders = folders);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = AppCopy.requestFailed);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _create({String name = ''}) async {
    final saved = await showFieldFormSheet(context, service: _service, initialName: name);
    if (saved == true) {
      _load();
      widget.care.refresh();
    }
  }

  Future<void> _quickAdd(String name) async {
    try {
      await _service.createField(name, '');
      _load();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    }
  }

  Future<void> _edit(FolderSummary f) async {
    final saved = await showFieldFormSheet(
      context,
      service: _service,
      fieldId: f.id,
      initialName: f.name,
      initialDescription: f.description ?? '',
    );
    if (saved == true) {
      _load();
      widget.care.refresh();
    }
  }

  Future<void> _delete(FolderSummary f) async {
    final ok = await confirmRemoval(
      context,
      title: 'Delete "${f.name}"?',
      message: f.total == 0
          ? 'This empty folder will be removed.'
          : 'The ${f.total} records inside are not deleted. They simply stop belonging to a field.',
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    try {
      await _service.deleteField(f.id);
      if (!mounted) return;
      showToast(context, 'The folder has been deleted.');
      _load();
      widget.care.refresh();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    }
  }

  Future<void> _open(FolderSummary f) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => FolderDetailScreen(care: widget.care, fieldId: f.id)),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final needle = _query.toLowerCase();
    final shown = _folders.where((f) => needle.isEmpty || f.name.toLowerCase().contains(needle)).toList();

    return SubPage(
      title: 'Medical Fields',
      floatingActionButton: PlumFab(onPressed: _create, tooltip: 'New medical field', icon: Icons.create_new_folder_outlined),
      onRefresh: _load,
      children: [
        if (_folders.isNotEmpty) ...[
          AppSearchField(
            controller: _search,
            hint: 'Search medical fields',
            onChanged: (v) => setState(() => _query = v.trim()),
          ),
          const SizedBox(height: 16),
        ],
        if (_loading && _folders.isEmpty)
          const LoadingBlock()
        else if (_error != null && _folders.isEmpty)
          ErrorBlock(message: _error!, onRetry: _load)
        else if (_folders.isEmpty) ...[
          EmptyStateCard(
            icon: Icons.folder_open_rounded,
            title: 'No medical fields yet',
            message: 'Create a folder for each specialty, such as Cardiology or Dermatology, '
                'to keep related doctors, prescriptions and reports together.',
            actionLabel: 'New medical field',
            onAction: _create,
          ),
          const SizedBox(height: 16),
          Text('Quick start', style: AppTextStyles.jakarta(size: 14, color: AppColors.plum)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in commonFields.take(4))
                FilterPill(label: f, icon: Icons.add_rounded, selected: false, onTap: () => _quickAdd(f)),
            ],
          ),
        ] else if (shown.isEmpty)
          EmptyStateCard(
            icon: Icons.search_off_rounded,
            title: 'No fields match "$_query"',
            message: 'Try a different name, or create a new folder.',
            actionLabel: 'New medical field',
            onAction: () => _create(name: _query),
          )
        else
          for (final f in shown) ...[
            _FolderCard(folder: f, onTap: () => _open(f), onEdit: () => _edit(f), onDelete: () => _delete(f)),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

class _FolderCard extends StatelessWidget {
  final FolderSummary folder;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _FolderCard({required this.folder, required this.onTap, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final f = folder;
    return DashboardCard(
      radius: 26,
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 6, 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: AppColors.plum, borderRadius: BorderRadius.circular(16)),
                child: const Icon(Icons.folder_rounded, color: AppColors.popcorn, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(f.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.jakarta(size: 16, color: AppColors.plum)),
                    if (f.description != null && f.description!.isNotEmpty)
                      Text(f.description!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.interText(size: 13)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _Count(Icons.medical_services_outlined, f.doctorCount, 'Doctors'),
                        _Count(Icons.receipt_long_outlined, f.prescriptionCount, 'Rx'),
                        _Count(Icons.science_outlined, f.labReportCount, 'Reports'),
                        _Count(Icons.medication_outlined, f.medicineCount, 'Medicines'),
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Folder options',
                color: AppColors.card,
                icon: const Icon(Icons.more_vert_rounded, color: AppColors.mutedText),
                onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  final IconData icon;
  final int count;
  final String label;
  const _Count(this.icon, this.count, this.label);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: AppColors.mutedFill, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.olive),
          const SizedBox(width: 4),
          Text('$count $label', style: AppTextStyles.jakarta(size: 11, weight: FontWeight.w600, color: AppColors.olive)),
        ],
      ),
    );
  }
}
