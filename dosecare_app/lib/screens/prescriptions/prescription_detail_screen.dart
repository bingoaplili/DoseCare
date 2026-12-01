import 'package:flutter/material.dart';

import '../../models/medication_models.dart';
import '../../models/records_models.dart';
import '../../services/api_service.dart';
import '../../services/medication_service.dart';
import '../../services/records_service.dart';
import '../../state/care_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/app_copy.dart';
import '../../utils/attachment_picker.dart';
import '../../utils/date_labels.dart';
import '../../utils/toast.dart';
import '../../widgets/async_blocks.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/dashboard/dashboard_card.dart';
import '../../widgets/record_card.dart';
import '../../widgets/sheets/change_brand_sheet.dart';
import '../../widgets/sheets/prescription_sheets.dart';
import '../../widgets/sub_page.dart';
import '../doctors/doctor_detail_screen.dart';
import '../records/file_viewer_screen.dart';
import 'prescription_history_screen.dart' show prescriptionStatusColor, prescriptionStatusLabel;

/// One prescription: details, its medicines, and attached photos / PDFs.
class PrescriptionDetailScreen extends StatefulWidget {
  final CareController care;
  final int prescriptionId;

  const PrescriptionDetailScreen({super.key, required this.care, required this.prescriptionId});

  @override
  State<PrescriptionDetailScreen> createState() => _PrescriptionDetailScreenState();
}

class _PrescriptionDetailScreenState extends State<PrescriptionDetailScreen> {
  final _records = RecordsService();
  final _medication = MedicationService();

  PrescriptionRecord? _rx;
  List<AttachmentRecord> _attachments = const [];
  String? _error;
  bool _loading = true;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _rx == null;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _records.prescription(widget.prescriptionId),
        _records.attachments(widget.prescriptionId),
      ]);
      if (!mounted) return;
      setState(() {
        _rx = results[0] as PrescriptionRecord;
        _attachments = results[1] as List<AttachmentRecord>;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = AppCopy.requestFailed);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit(PrescriptionRecord rx) async {
    try {
      final results = await Future.wait([_records.doctors(), _records.fields()]);
      if (!mounted) return;
      final saved = await showPrescriptionEditSheet(
        context,
        service: _records,
        prescription: rx,
        doctors: results[0] as List<DoctorRecord>,
        fields: results[1] as List<FieldRecord>,
      );
      if (saved == true && mounted) {
        showToast(context, 'Prescription updated.');
        await widget.care.refresh();
        _load();
      }
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    }
  }

  Future<void> _changeStatus(PrescriptionRecord rx, String status, String message) async {
    try {
      await _medication.setStatus(rx.id, status);
      await widget.care.refresh();
      if (mounted) showToast(context, message);
      _load();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    }
  }

  Future<void> _delete(PrescriptionRecord rx) async {
    final count = rx.medicines.length;
    final ok = await confirmRemoval(
      context,
      title: 'Delete prescription?',
      message: 'This removes the prescription, its $count ${count == 1 ? 'medicine' : 'medicines'}, '
          'schedules, stock records and attached photos.',
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    try {
      await _medication.deletePrescription(rx.id);
      await widget.care.refresh();
      if (!mounted) return;
      showToast(context, 'The prescription has been deleted.');
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    }
  }

  Future<void> _addAttachment() async {
    final picked = await pickAttachment(context);
    if (picked == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      await _records.uploadAttachment(widget.prescriptionId, picked.bytes, picked.name);
      if (!mounted) return;
      showToast(context, 'File attached.');
      await widget.care.refresh();
      _load();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _deleteAttachment(AttachmentRecord a) async {
    final ok = await confirmRemoval(
      context,
      title: 'Remove attachment?',
      message: '"${a.filename}" will be removed from this prescription.',
    );
    if (!ok || !mounted) return;
    try {
      await _records.deleteAttachment(a.id);
      await widget.care.refresh();
      _load();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    }
  }

  void _view(AttachmentRecord a) {
    openFileViewer(
      context,
      title: a.filename,
      isPdf: a.isPdf,
      loader: () => _records.downloadAttachment(a.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rx = _rx;
    return SubPage(
      title: 'Prescription',
      onRefresh: _load,
      actions: [
        if (rx != null)
          PopupMenuButton<String>(
            tooltip: 'More',
            color: AppColors.card,
            onSelected: (v) {
              switch (v) {
                case 'edit':
                  _edit(rx);
                  break;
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
              const PopupMenuItem(value: 'edit', child: Text('Edit details')),
              if (rx.isDraft) const PopupMenuItem(value: 'activate', child: Text('Activate')),
              if (rx.isActive) const PopupMenuItem(value: 'complete', child: Text('Mark as completed')),
              if (rx.isCompleted) const PopupMenuItem(value: 'activate', child: Text('Reactivate')),
              const PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
      ],
      children: [
        if (_loading && rx == null)
          const LoadingBlock()
        else if (rx == null)
          ErrorBlock(message: _error ?? AppCopy.requestFailed, onRetry: _load)
        else ..._content(rx),
      ],
    );
  }

  List<Widget> _content(PrescriptionRecord rx) {
    return [
      DashboardCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(rx.title, style: AppTextStyles.jakarta(size: 20, weight: FontWeight.w700, color: AppColors.plum)),
                ),
                StatusChip(label: prescriptionStatusLabel(rx.status), color: prescriptionStatusColor(rx.status)),
              ],
            ),
            const SizedBox(height: 10),
            DetailRow(icon: Icons.event_outlined, label: 'Prescription date', value: DateLabels.shortDate(rx.prescriptionDate)),
            DetailRow(icon: Icons.play_circle_outline_rounded, label: 'Start date', value: DateLabels.shortDate(rx.startDate)),
            DetailRow(icon: Icons.folder_open_rounded, label: 'Medical field', value: rx.fieldName),
            DetailRow(icon: Icons.notes_rounded, label: 'Notes', value: rx.notes),
            if (rx.doctorId != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => DoctorDetailScreen(care: widget.care, doctorId: rx.doctorId!)),
                  ),
                  icon: const Icon(Icons.medical_services_outlined, size: 18),
                  label: const Text('View doctor'),
                ),
              ),
          ],
        ),
      ),
      SectionTitle('Medicines (${rx.medicines.length})'),
      for (final m in rx.medicines) ...[
        RecordCard(
          icon: m.form.icon,
          title: m.prescribedLabel, // always what the doctor prescribed
          subtitle: '${m.form.label} • ${m.doseLabel}',
          extra: [
            if (m.genericName != null) 'Generic: ${m.genericName}',
            if (m.purchasedBrandName != null) 'Taking: ${m.takingLabel}',
            [for (final s in m.schedules) '${s.slot.label} ${s.timeLabel}'].join(', '),
          ].where((e) => e.isNotEmpty).join('\n'),
          trailing: TextButton(
            onPressed: () async {
              final result = await showChangeBrandSheet(context, medicineId: m.id);
              if (result != null) {
                await widget.care.refresh();
                if (mounted) _load();
              }
            },
            child: Text(m.purchasedBrandName == null ? 'Brand' : 'Change'),
          ),
        ),
        const SizedBox(height: 10),
      ],
      SectionTitle(
        'Photos & files (${_attachments.length})',
        trailing: TextButton.icon(
          onPressed: _uploading ? null : _addAttachment,
          icon: _uploading
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.add_a_photo_outlined, size: 18),
          label: Text(_uploading ? 'Uploading...' : 'Add'),
        ),
      ),
      if (_attachments.isEmpty)
        const RecordCard(
          icon: Icons.photo_library_outlined,
          title: 'No photos attached',
          subtitle: 'Attach a photo of the paper prescription so you always have it.',
        ),
      for (final a in _attachments) ...[
        RecordCard(
          icon: a.isPdf ? Icons.picture_as_pdf_outlined : Icons.image_outlined,
          title: a.filename,
          subtitle: '${a.isPdf ? 'PDF' : 'Image'} • ${formatFileSize(a.sizeBytes)}',
          onTap: () => _view(a),
          trailing: PopupMenuButton<String>(
            tooltip: 'Attachment options',
            color: AppColors.card,
            icon: const Icon(Icons.more_vert_rounded, color: AppColors.mutedText),
            onSelected: (v) => v == 'view' ? _view(a) : _deleteAttachment(a),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'view', child: Text('Open')),
              PopupMenuItem(value: 'delete', child: Text('Remove')),
            ],
          ),
        ),
        const SizedBox(height: 10),
      ],
    ];
  }
}
