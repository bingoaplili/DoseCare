import 'package:flutter/material.dart';
import '../../models/family_models.dart';
import '../../services/api_service.dart';
import '../../services/family_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_labels.dart';

/// Read-only dashboard of what someone shared with you. There is no button anywhere on this
/// screen that changes data, and the backend would refuse it anyway.
class SharedViewScreen extends StatefulWidget {
  final FamilyShare share;
  const SharedViewScreen({super.key, required this.share});

  @override
  State<SharedViewScreen> createState() => _SharedViewScreenState();
}

class _SharedViewScreenState extends State<SharedViewScreen> {
  final _service = FamilyService();
  List<SharedMedicine> _medicines = [];
  List<SharedDose> _doses = [];
  bool _loading = true;
  String? _error;

  bool get _canSeeAdherence => widget.share.permissions.contains('adherence');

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
      final meds = await _service.medicines(widget.share.id);
      final doses = _canSeeAdherence ? await _service.adherence(widget.share.id) : <SharedDose>[];
      if (!mounted) return;
      setState(() {
        _medicines = meds;
        _doses = doses;
        _loading = false;
      });
    } on ApiException catch (e) {
      // e.g. 403 once the owner has stopped sharing: access ends immediately.
      if (mounted) setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _leave() async {
    try {
      await _service.endShare(widget.share.id);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  IconData _icon(String status) => switch (status) {
        'taken' => Icons.check_circle_rounded,
        'skipped' => Icons.remove_circle_outline_rounded,
        _ => Icons.cancel_outlined,
      };

  Color _color(String status) => switch (status) {
        'taken' => AppColors.success,
        'skipped' => AppColors.warning,
        _ => AppColors.error,
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(widget.share.ownerName ?? 'Family member'),
        actions: [TextButton(onPressed: _leave, child: const Text('Leave'))],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.all(16), children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: AppColors.info, borderRadius: BorderRadius.circular(12)),
                      child: Text('View only. You can see what was shared with you, but you cannot change anything.',
                          style: AppTextStyles.interText(size: 13, color: AppColors.plum)),
                    ),
                    const SizedBox(height: 16),
                    Text('Medicines', style: AppTextStyles.jakarta(size: 17, color: AppColors.plum)),
                    const SizedBox(height: 8),
                    if (_medicines.isEmpty) Text('No medicines are shared right now.', style: AppTextStyles.interText()),
                    for (final m in _medicines)
                      Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(m.activeLabel, style: AppTextStyles.jakarta(size: 17, color: AppColors.plum)),
                            if (m.prescribedLabel != null && m.brandChanged) ...[
                              Text('Purchased medicine: ${m.activeLabel}', style: AppTextStyles.interText(size: 13, color: AppColors.plum, weight: FontWeight.w600)),
                              Text('Doctor prescribed: ${m.prescribedLabel}', style: AppTextStyles.interText(size: 13, color: AppColors.olive)),
                            ] else if (m.prescribedLabel != null)
                              Text('Doctor prescribed: ${m.prescribedLabel}', style: AppTextStyles.interText(size: 13, color: AppColors.olive)),
                            if ((m.genericName ?? '').isNotEmpty) Text('Generic: ${m.genericName}', style: AppTextStyles.interText(size: 13)),
                            if (m.doseAmount != null) Text('Dose: ${m.doseAmount!.toStringAsFixed(m.doseAmount! % 1 == 0 ? 0 : 1)} ${m.form ?? ''}', style: AppTextStyles.interText(size: 13)),
                            for (final t in m.reminderTimes) Text('Reminder: $t', style: AppTextStyles.interText(size: 13)),
                            if ((m.notes ?? '').isNotEmpty) Text(m.notes!, style: AppTextStyles.interText(size: 12.5, color: AppColors.olive)),
                          ]),
                        ),
                      ),
                    if (_canSeeAdherence) ...[
                      const SizedBox(height: 12),
                      Text('Last 14 days', style: AppTextStyles.jakarta(size: 17, color: AppColors.plum)),
                      const SizedBox(height: 8),
                      if (_doses.isEmpty) Text('No doses to show.', style: AppTextStyles.interText()),
                      for (final d in _doses)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(_icon(d.status), color: _color(d.status)),
                          title: Text(d.medicineName),
                          subtitle: Text('${DateLabels.shortDate(d.date)} • ${d.time} • ${d.status}'),
                        ),
                    ],
                  ]),
                ),
    );
  }
}
