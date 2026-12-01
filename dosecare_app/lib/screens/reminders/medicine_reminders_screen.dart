import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../models/dose_notification_models.dart';
import '../../models/medication_models.dart';
import '../../services/medication_service.dart';
import '../../state/care_controller.dart';
import '../../services/api_service.dart';
import '../../services/dose_notification_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

/// Shows the upcoming medicine notifications (exactly what the backend plan says, using the
/// active medicine name), lets the user allow notifications, and re-creates the schedule.
class MedicineRemindersScreen extends StatefulWidget {
  final CareController care;
  const MedicineRemindersScreen({super.key, required this.care});

  @override
  State<MedicineRemindersScreen> createState() => _MedicineRemindersScreenState();
}

class _MedicineRemindersScreenState extends State<MedicineRemindersScreen> {
  final _service = DoseNotificationService.instance;
  final _medicationService = MedicationService();
  List<PlannedNotification> _plan = [];
  bool _allowed = false, _exact = true, _loading = true;
  String? _message;

  bool get _android => defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh({bool reschedule = false}) async {
    setState(() => _loading = true);
    try {
      await _service.init();
      _allowed = await _service.permissionGranted();
      _exact = await _service.canScheduleExact();
      _plan = await _service.fetchPlan();
      if (reschedule && _allowed) {
        final count = await _service.schedule(_plan);
        _message = 'Scheduled $count notifications on this phone.';
      }
    } on ApiException catch (e) {
      _message = e.message;
    } catch (e) {
      _message = 'Something went wrong. Please try again.';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _allow() async {
    final granted = await _service.requestPermission();
    if (!granted && mounted) {
      setState(() => _message = 'Notifications are off. Turn them on for DoseCare in your phone settings.');
      return;
    }
    await _refresh(reschedule: true);
  }

  List<MedicineRecord> get _medicines => [
        for (final rx in widget.care.prescriptions)
          if (rx.status == 'active') ...rx.medicines,
      ];

  Future<void> _changed() async {
    await widget.care.refresh();
    await _service.syncFromServer(); // pausing or re-timing updates the phone's notifications
    await _refresh();
  }

  Future<void> _togglePause(MedicineRecord m) async {
    try {
      if (m.isPaused) {
        await _medicationService.resumeMedicine(m.id, DateTime.now());
      } else {
        await _medicationService.pauseMedicine(m.id, DateTime.now());
      }
      await _changed();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _editTimes(MedicineRecord m) async {
    final picked = <String, TimeOfDay>{
      for (final s in m.schedules)
        s.slot.api: TimeOfDay(hour: int.parse(s.time.split(':')[0]), minute: int.parse(s.time.split(':')[1])),
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text('Times for ${m.takingLabel}'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final s in m.schedules)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(s.slot.label),
                trailing: TextButton(
                  child: Text(picked[s.slot.api]!.format(context)),
                  onPressed: () async {
                    final t = await showTimePicker(context: context, initialTime: picked[s.slot.api]!);
                    if (t != null) setLocal(() => picked[s.slot.api] = t);
                  },
                ),
              ),
            const Text('Doses you already recorded are not changed.', style: TextStyle(fontSize: 12)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await _medicationService.setReminderTimes(m.id, {for (final e in picked.entries) e.key: formatHm(e.value)});
      await _changed();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  String _when(DateTime t) =>
      '${t.day}/${t.month} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Medicine reminders')),
      body: RefreshIndicator(
        onRefresh: () => _refresh(reschedule: true),
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(_allowed ? Icons.notifications_active_rounded : Icons.notifications_off_rounded, color: _allowed ? AppColors.success : AppColors.warning),
                  const SizedBox(width: 8),
                  Text(_allowed ? 'Notifications are on' : 'Notifications are off', style: AppTextStyles.jakarta(size: 15, color: AppColors.plum)),
                ]),
                if (!_allowed) ...[
                  const SizedBox(height: 8),
                  ElevatedButton(onPressed: _allow, child: const Text('Allow notifications')),
                ],
                if (_allowed && _android && !_exact) ...[
                  const SizedBox(height: 8),
                  Text('Android may delay reminders by a few minutes unless you allow exact alarms.', style: AppTextStyles.interText(size: 13)),
                  TextButton(onPressed: () async { await _service.requestExactAlarms(); await _refresh(reschedule: true); }, child: const Text('Allow exact alarms')),
                ],
                if (_allowed) TextButton(onPressed: () => _refresh(reschedule: true), child: const Text('Refresh schedule')),
                if (_message != null) Text(_message!, style: AppTextStyles.interText(size: 13, color: AppColors.olive)),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          Text('Your medicines', style: AppTextStyles.jakarta(size: 17, color: AppColors.plum)),
          const SizedBox(height: 4),
          if (_medicines.isEmpty) Text('No active medicines yet.', style: AppTextStyles.interText()),
          for (final m in _medicines)
            Card(
              margin: const EdgeInsets.only(top: 8),
              child: ListTile(
                title: Text(m.takingLabel, style: AppTextStyles.jakarta(size: 15, color: AppColors.plum)),
                subtitle: Text(
                  '${m.schedules.map((s) => s.timeLabel).join(' • ')}\n${m.repeatLabel} • ${m.courseLabel}'
                  '${m.isPaused ? '\nPaused since ${m.pausedSince!.day}/${m.pausedSince!.month}' : ''}',
                  style: AppTextStyles.interText(size: 12.5, color: m.isPaused ? AppColors.warning : AppColors.olive),
                ),
                isThreeLine: true,
                trailing: PopupMenuButton<String>(
                  onSelected: (v) => v == 'pause' ? _togglePause(m) : _editTimes(m),
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'pause', child: Text(m.isPaused ? 'Resume reminders' : 'Pause reminders')),
                    const PopupMenuItem(value: 'times', child: Text('Change times')),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          Text('Coming up', style: AppTextStyles.jakarta(size: 17, color: AppColors.plum)),
          const SizedBox(height: 8),
          if (_loading) const Center(child: CircularProgressIndicator()),
          if (!_loading && _plan.isEmpty) Text('No upcoming medicine reminders. Confirm a prescription with a schedule to get them.', style: AppTextStyles.interText()),
          for (final n in _plan)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(n.isAdvance ? Icons.schedule_rounded : Icons.alarm_rounded, color: AppColors.cerulean),
              title: Text(n.body),
              subtitle: Text(_when(n.fireAt)),
            ),
          const SizedBox(height: 16),
          Text(
            'Good to know: reminders are scheduled on this phone, so they work without internet once scheduled. '
            'Phones can still delay or block them: on Android, battery saver and "optimise battery" settings may stop reminders '
            '(allow DoseCare to run in the background); on iPhone, notifications follow Focus and Do Not Disturb settings. '
            'Reminders are an aid, not a guarantee. The one-hour warning and the at-the-time reminder both use the medicine you actually bought.',
            style: AppTextStyles.interText(size: 12.5),
          ),
        ]),
      ),
    );
  }
}
