import 'package:flutter/material.dart';

import '../../models/medication_models.dart';
import '../../models/records_models.dart';
import '../../services/api_service.dart';
import '../../services/records_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/app_copy.dart';
import '../../utils/date_labels.dart';
import '../../utils/toast.dart';
import '../../widgets/app_button.dart';
import '../../widgets/async_blocks.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/dashboard/dashboard_card.dart';
import '../../widgets/record_card.dart';
import '../../widgets/sheets/lab_report_sheet.dart';
import '../../widgets/sub_page.dart';
import 'file_viewer_screen.dart';
import 'lab_reports_screen.dart' show labReportIcon;

/// One lab report: details, preview/open the file, edit and delete.
class LabReportDetailScreen extends StatefulWidget {
  final int reportId;
  const LabReportDetailScreen({super.key, required this.reportId});

  @override
  State<LabReportDetailScreen> createState() => _LabReportDetailScreenState();
}

class _LabReportDetailScreenState extends State<LabReportDetailScreen> {
  final _service = RecordsService();
  LabReportRecord? _report;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _report == null;
      _error = null;
    });
    try {
      final report = await _service.labReport(widget.reportId);
      if (mounted) setState(() => _report = report);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = AppCopy.requestFailed);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit(LabReportRecord report) async {
    List<FieldRecord> fields = const [];
    try {
      fields = await _service.fields();
    } on ApiException {
      // The sheet still works without the field chips.
    }
    if (!mounted) return;
    final saved = await showLabReportSheet(context, service: _service, fields: fields, existing: report);
    if (saved == true && mounted) {
      showToast(context, 'Report updated.');
      _load();
    }
  }

  Future<void> _delete(LabReportRecord report) async {
    final ok = await confirmRemoval(
      context,
      title: 'Delete report?',
      message: '"${report.title}" and its attached file will be removed.',
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    try {
      await _service.deleteLabReport(report.id);
      if (!mounted) return;
      showToast(context, 'The report has been deleted.');
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    }
  }

  void _openFile(LabReportRecord report) {
    openFileViewer(
      context,
      title: report.filename ?? report.title,
      isPdf: report.isPdf,
      loader: () => _service.downloadLabReportFile(report.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    return SubPage(
      title: 'Report',
      onRefresh: _load,
      actions: [
        if (report != null)
          PopupMenuButton<String>(
            tooltip: 'More',
            color: AppColors.card,
            onSelected: (v) => v == 'edit' ? _edit(report) : _delete(report),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit')),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
      ],
      children: [
        if (_loading && report == null)
          const LoadingBlock()
        else if (report == null)
          ErrorBlock(message: _error ?? AppCopy.requestFailed, onRetry: _load)
        else ...[
          DashboardCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(report.title, style: AppTextStyles.jakarta(size: 20, weight: FontWeight.w700, color: AppColors.plum)),
                const SizedBox(height: 10),
                DetailRow(icon: Icons.event_outlined, label: 'Report date', value: DateLabels.shortDate(report.reportDate)),
                DetailRow(icon: Icons.biotech_outlined, label: 'Type', value: report.reportType),
                DetailRow(icon: Icons.folder_open_rounded, label: 'Medical field', value: report.fieldName),
                DetailRow(icon: Icons.notes_rounded, label: 'Notes', value: report.notes),
              ],
            ),
          ),
          const SectionTitle('File'),
          if (report.hasFile) ...[
            RecordCard(
              icon: labReportIcon(report),
              title: report.filename ?? 'Attached file',
              subtitle: '${report.isPdf ? 'PDF' : 'Image'} • ${formatFileSize(report.sizeBytes)}',
            ),
            const SizedBox(height: 14),
            AppButton(label: report.isPdf ? 'Open PDF' : 'View image', trailingIcon: Icons.open_in_new_rounded, onPressed: () => _openFile(report)),
          ] else
            const RecordCard(
              icon: Icons.attach_file_rounded,
              title: 'No file attached',
              subtitle: 'Edit this report to attach a PDF or photo.',
            ),
        ],
      ],
    );
  }
}
