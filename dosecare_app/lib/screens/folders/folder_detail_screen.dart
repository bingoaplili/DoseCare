import 'package:flutter/material.dart';

import '../../models/medication_models.dart';
import '../../models/records_models.dart';
import '../../services/api_service.dart';
import '../../services/records_service.dart';
import '../../state/care_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/app_copy.dart';
import '../../utils/date_labels.dart';
import '../../utils/toast.dart';
import '../../widgets/app_search_field.dart';
import '../../widgets/async_blocks.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/filter_pill.dart';
import '../../widgets/record_card.dart';
import '../../widgets/sheets/field_form_sheet.dart';
import '../../widgets/sheets/lab_report_sheet.dart';
import '../../widgets/sub_page.dart';
import '../doctors/doctor_detail_screen.dart';
import '../prescriptions/prescription_detail_screen.dart';
import '../prescriptions/prescription_history_screen.dart' show prescriptionStatusColor, prescriptionStatusLabel;
import '../records/lab_report_detail_screen.dart';
import '../records/lab_reports_screen.dart' show labReportIcon;

enum _Section { all, doctors, prescriptions, reports, medicines }

/// Everything that belongs to one medical field: its doctors, prescriptions,
/// lab reports and medicines. These are views of the existing records (no
/// copies), so nothing is ever duplicated.
class FolderDetailScreen extends StatefulWidget {
  final CareController care;
  final int fieldId;

  const FolderDetailScreen({super.key, required this.care, required this.fieldId});

  @override
  State<FolderDetailScreen> createState() => _FolderDetailScreenState();
}

class _FolderDetailScreenState extends State<FolderDetailScreen> {
  final _service = RecordsService();
  final _search = TextEditingController();

  FolderDetail? _folder;
  String? _error;
  bool _loading = true;
  String _query = '';
  _Section _section = _Section.all;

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
      _loading = _folder == null;
      _error = null;
    });
    try {
      final folder = await _service.folderDetail(widget.fieldId);
      if (mounted) setState(() => _folder = folder);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = AppCopy.requestFailed);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit(FieldRecord field) async {
    final saved = await showFieldFormSheet(
      context,
      service: _service,
      fieldId: field.id,
      initialName: field.name,
      initialDescription: field.description ?? '',
    );
    if (saved == true) {
      _load();
      widget.care.refresh();
    }
  }

  Future<void> _delete(FolderDetail folder) async {
    final ok = await confirmRemoval(
      context,
      title: 'Delete "${folder.field.name}"?',
      message: 'The records inside are not deleted. They simply stop belonging to a field.',
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    try {
      await _service.deleteField(folder.field.id);
      await widget.care.refresh();
      if (!mounted) return;
      showToast(context, 'The folder has been deleted.');
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    }
  }

  Future<void> _addReport(FolderDetail folder) async {
    List<FieldRecord> fields = [folder.field];
    try {
      fields = await _service.fields();
    } on ApiException {
      // The folder itself is enough to file the report.
    }
    if (!mounted) return;
    final saved = await showLabReportSheet(context, service: _service, fields: fields, presetFieldId: folder.field.id);
    if (saved == true) _load();
  }

  Future<void> _push(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final folder = _folder;
    return SubPage(
      title: folder?.field.name ?? 'Medical field',
      onRefresh: _load,
      actions: [
        if (folder != null)
          PopupMenuButton<String>(
            tooltip: 'More',
            color: AppColors.card,
            onSelected: (v) => v == 'edit' ? _edit(folder.field) : _delete(folder),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit folder')),
              PopupMenuItem(value: 'delete', child: Text('Delete folder')),
            ],
          ),
      ],
      children: [
        if (_loading && folder == null)
          const LoadingBlock()
        else if (folder == null)
          ErrorBlock(message: _error ?? AppCopy.requestFailed, onRetry: _load)
        else ..._content(folder),
      ],
    );
  }

  List<Widget> _content(FolderDetail folder) {
    final q = _query;
    final doctors = folder.doctors
        .where((d) => matchesQuery(q, [d.name, d.specialization, d.hospital, d.fieldName]))
        .toList();
    final prescriptions = folder.prescriptions
        .where((p) => matchesQuery(q, [p.doctorName, p.status, ...p.medicineNames]))
        .toList();
    final reports = folder.labReports.where((r) => matchesQuery(q, [r.title, r.reportType, r.notes])).toList();
    final medicines = folder.medicines.where((m) => matchesQuery(q, [m.name, m.strength])).toList();

    bool show(_Section s) => _section == _Section.all || _section == s;
    final nothing = doctors.isEmpty && prescriptions.isEmpty && reports.isEmpty && medicines.isEmpty;

    return [
      if (folder.field.description != null && folder.field.description!.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 12),
          child: Text(folder.field.description!, style: AppTextStyles.interText(size: 14)),
        ),
      ],
      AppSearchField(
        controller: _search,
        hint: 'Search inside this folder',
        onChanged: (v) => setState(() => _query = v.trim()),
      ),
      const SizedBox(height: 12),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const ClampingScrollPhysics(),
        child: Row(
          children: [
            for (final entry in <(_Section, String)>[
              (_Section.all, 'All'),
              (_Section.doctors, 'Doctors (${folder.doctors.length})'),
              (_Section.prescriptions, 'Prescriptions (${folder.prescriptions.length})'),
              (_Section.reports, 'Reports (${folder.labReports.length})'),
              (_Section.medicines, 'Medicines (${folder.medicines.length})'),
            ]) ...[
              FilterPill(label: entry.$2, selected: _section == entry.$1, onTap: () => setState(() => _section = entry.$1)),
              const SizedBox(width: 8),
            ],
          ],
        ),
      ),
      if (nothing)
        Padding(
          padding: const EdgeInsets.only(top: 24),
          child: RecordCard(
            icon: q.isEmpty ? Icons.folder_open_rounded : Icons.search_off_rounded,
            title: q.isEmpty ? 'This folder is empty' : 'Nothing matches "$q"',
            subtitle: q.isEmpty
                ? 'Link doctors, prescriptions or reports to this field and they appear here.'
                : 'Try a different search.',
          ),
        ),
      if (show(_Section.doctors) && doctors.isNotEmpty) ...[
        const SectionTitle('Doctors'),
        for (final d in doctors) ...[
          RecordCard(
            icon: Icons.medical_services_outlined,
            title: d.name,
            subtitle: d.subtitle,
            trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.mutedText),
            onTap: () => _push(DoctorDetailScreen(care: widget.care, doctorId: d.id)),
          ),
          const SizedBox(height: 10),
        ],
      ],
      if (show(_Section.prescriptions) && prescriptions.isNotEmpty) ...[
        const SectionTitle('Prescriptions'),
        for (final p in prescriptions) ...[
          RecordCard(
            icon: Icons.receipt_long_outlined,
            title: p.title,
            subtitle: [if (p.doctorName != null) p.doctorName!, DateLabels.shortDate(p.date)].join(' • '),
            trailing: StatusChip(label: prescriptionStatusLabel(p.status), color: prescriptionStatusColor(p.status)),
            onTap: () => _push(PrescriptionDetailScreen(care: widget.care, prescriptionId: p.id)),
          ),
          const SizedBox(height: 10),
        ],
      ],
      if (show(_Section.reports)) ...[
        SectionTitle(
          'Lab reports',
          trailing: TextButton.icon(
            onPressed: () => _addReport(folder),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add report'),
          ),
        ),
        if (reports.isEmpty && !nothing)
          const RecordCard(
            icon: Icons.science_outlined,
            title: 'No reports here',
            subtitle: 'Add a lab report to keep it in this folder.',
          ),
        for (final r in reports) ...[
          RecordCard(
            icon: labReportIcon(r),
            title: r.title,
            subtitle: r.subtitle,
            trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.mutedText),
            onTap: () => _push(LabReportDetailScreen(reportId: r.id)),
          ),
          const SizedBox(height: 10),
        ],
      ],
      if (show(_Section.medicines) && medicines.isNotEmpty) ...[
        const SectionTitle('Medicines'),
        for (final m in medicines) ...[
          RecordCard(
            icon: m.form.icon,
            title: m.name,
            subtitle: [if (m.strength != null && m.strength!.isNotEmpty) m.strength!, m.form.label].join(' • '),
            trailing: StatusChip(label: prescriptionStatusLabel(m.prescriptionStatus), color: prescriptionStatusColor(m.prescriptionStatus)),
            onTap: () => _push(PrescriptionDetailScreen(care: widget.care, prescriptionId: m.prescriptionId)),
          ),
          const SizedBox(height: 10),
        ],
      ],
    ];
  }
}
