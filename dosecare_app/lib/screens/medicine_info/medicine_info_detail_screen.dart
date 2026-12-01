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
import '../../widgets/async_blocks.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/dashboard/dashboard_card.dart';
import '../../widgets/record_card.dart';
import '../../widgets/sheets/medicine_info_sheet.dart';
import '../../widgets/sub_page.dart';
import '../doctors/doctor_detail_screen.dart';
import '../prescriptions/prescription_detail_screen.dart';

/// Details of one medicine library entry, linked to its doctor and
/// prescription(s).
class MedicineInfoDetailScreen extends StatefulWidget {
  final CareController care;
  final int infoId;
  final List<DoctorRecord> doctors;

  const MedicineInfoDetailScreen({super.key, required this.care, required this.infoId, required this.doctors});

  @override
  State<MedicineInfoDetailScreen> createState() => _MedicineInfoDetailScreenState();
}

class _MedicineInfoDetailScreenState extends State<MedicineInfoDetailScreen> {
  final _service = RecordsService();
  MedicineInfoRecord? _info;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final info = await _service.medicineInfo(widget.infoId);
      if (mounted) setState(() => _info = info);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = AppCopy.requestFailed);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit(MedicineInfoRecord info) async {
    final saved = await showMedicineInfoSheet(
      context,
      service: _service,
      doctors: widget.doctors,
      prescriptions: widget.care.prescriptions,
      existing: info,
    );
    if (saved != null && mounted) {
      setState(() => _info = saved);
      showToast(context, 'Medicine info updated.');
    }
  }

  Future<void> _delete(MedicineInfoRecord info) async {
    final ok = await confirmRemoval(
      context,
      title: 'Delete medicine info?',
      message: '"${info.name}" will be removed from your library. Your prescriptions and schedules are not affected.',
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    try {
      await _service.deleteMedicineInfo(info.id);
      if (!mounted) return;
      showToast(context, 'Removed from your library.');
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    }
  }

  /// Prescriptions that contain a medicine with the same name.
  List<PrescriptionRecord> _matchingPrescriptions(MedicineInfoRecord info) {
    final name = info.name.toLowerCase();
    return widget.care.prescriptions.where((p) => p.medicines.any((m) => m.name.toLowerCase() == name)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    return SubPage(
      title: info?.name ?? 'Medicine info',
      actions: [
        if (info != null)
          PopupMenuButton<String>(
            tooltip: 'More',
            color: AppColors.card,
            onSelected: (v) => v == 'edit' ? _edit(info) : _delete(info),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit')),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
      ],
      children: [
        if (_loading && info == null)
          const LoadingBlock()
        else if (info == null)
          ErrorBlock(message: _error ?? AppCopy.requestFailed, onRetry: _load)
        else ..._content(info),
      ],
    );
  }

  List<Widget> _content(MedicineInfoRecord info) {
    final matches = _matchingPrescriptions(info);
    return [
      DashboardCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(color: AppColors.popcornDeep, borderRadius: BorderRadius.circular(18)),
                  child: Icon(info.form.icon, color: AppColors.plum, size: 27),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(info.name, style: AppTextStyles.jakarta(size: 20, weight: FontWeight.w700, color: AppColors.plum)),
                      Text(info.form.label, style: AppTextStyles.interText(size: 13.5)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DetailRow(icon: Icons.scale_outlined, label: 'Dosage', value: info.dosage),
            DetailRow(icon: Icons.category_outlined, label: 'Category', value: info.category),
            DetailRow(icon: Icons.notes_rounded, label: 'Notes', value: info.notes),
          ],
        ),
      ),
      const SectionTitle('Linked records'),
      if (info.doctorId == null && info.prescriptionId == null && matches.isEmpty)
        const RecordCard(
          icon: Icons.link_off_rounded,
          title: 'Nothing linked yet',
          subtitle: 'Edit this entry to link a doctor or a prescription.',
        ),
      if (info.doctorId != null) ...[
        RecordCard(
          icon: Icons.medical_services_outlined,
          title: info.doctorName ?? 'Doctor',
          subtitle: 'Prescribing doctor',
          trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.mutedText),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => DoctorDetailScreen(care: widget.care, doctorId: info.doctorId!)),
          ),
        ),
        const SizedBox(height: 10),
      ],
      if (info.prescriptionId != null) ...[
        RecordCard(
          icon: Icons.description_outlined,
          title: 'Linked prescription',
          subtitle: info.prescriptionLabel,
          trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.mutedText),
          onTap: () => _openPrescription(info.prescriptionId!),
        ),
        const SizedBox(height: 10),
      ],
      if (matches.isNotEmpty) ...[
        const SectionTitle('Used in your prescriptions'),
        for (final p in matches) ...[
          RecordCard(
            icon: Icons.receipt_long_outlined,
            title: p.title,
            subtitle: '${DateLabels.shortDate(p.prescriptionDate)} • ${p.status[0].toUpperCase()}${p.status.substring(1)}',
            trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.mutedText),
            onTap: () => _openPrescription(p.id),
          ),
          const SizedBox(height: 10),
        ],
      ],
    ];
  }

  void _openPrescription(int id) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PrescriptionDetailScreen(care: widget.care, prescriptionId: id)),
    );
  }
}
