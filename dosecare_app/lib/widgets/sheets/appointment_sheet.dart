import 'package:flutter/material.dart';

import '../../models/medication_models.dart';
import '../../models/records_models.dart';
import '../../services/api_service.dart';
import '../../services/records_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/date_labels.dart';
import 'form_fields.dart';
import 'sheet_widgets.dart';

enum AppointmentSheetMode { add, edit, reschedule, followUp }

/// Create, edit, reschedule an appointment, or schedule a follow-up from one.
///
/// * add:        needs [doctorId] (or [doctors] to choose from).
/// * edit / reschedule: needs [existing].
/// * followUp:   needs [existing] (the appointment being followed up).
/// Returns the saved appointment, or null if cancelled.
Future<AppointmentRecord?> showAppointmentSheet(
  BuildContext context, {
  required RecordsService service,
  int? doctorId,
  List<DoctorRecord> doctors = const [],
  AppointmentRecord? existing,
  AppointmentSheetMode mode = AppointmentSheetMode.add,
}) {
  return showDoseCareSheet<AppointmentRecord>(
    context,
    (_) => _AppointmentSheet(service: service, doctorId: doctorId, doctors: doctors, existing: existing, mode: mode),
  );
}

class _AppointmentSheet extends StatefulWidget {
  final RecordsService service;
  final int? doctorId;
  final List<DoctorRecord> doctors;
  final AppointmentRecord? existing;
  final AppointmentSheetMode mode;

  const _AppointmentSheet({
    required this.service,
    required this.doctorId,
    required this.doctors,
    required this.existing,
    required this.mode,
  });

  @override
  State<_AppointmentSheet> createState() => _AppointmentSheetState();
}

class _AppointmentSheetState extends State<_AppointmentSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _reason;
  late final TextEditingController _clinic;
  late final TextEditingController _location;
  late final TextEditingController _notes;
  late DateTime _date;
  TimeOfDay? _time;
  int? _doctorId;
  bool _dayBefore = true;
  bool _onDay = true;
  DateTime? _custom;

  // Add mode only: optionally schedule the next visit at the same time.
  bool _withFollowUp = false;
  DateTime? _followDate;
  TimeOfDay? _followTime;

  bool _saving = false;
  String? _error;

  AppointmentRecord? get _e => widget.existing;
  bool get _isFollowUp => widget.mode == AppointmentSheetMode.followUp;
  bool get _isEdit => widget.mode == AppointmentSheetMode.edit || widget.mode == AppointmentSheetMode.reschedule;

  @override
  void initState() {
    super.initState();
    final e = _e;
    final base = DateTime.now();
    if (_isFollowUp && e != null) {
      _reason = TextEditingController(text: 'Follow-up');
      _clinic = TextEditingController(text: e.clinic ?? '');
      _location = TextEditingController(text: e.location ?? '');
      _notes = TextEditingController();
      _date = e.followUpDate ?? e.visitDate.add(const Duration(days: 14));
      _time = e.followUpTime ?? e.visitTime;
      _doctorId = e.doctorId;
    } else if (_isEdit && e != null) {
      _reason = TextEditingController(text: e.reason ?? '');
      _clinic = TextEditingController(text: e.clinic ?? '');
      _location = TextEditingController(text: e.location ?? '');
      _notes = TextEditingController(text: e.notes ?? '');
      _date = e.visitDate;
      _time = e.visitTime;
      _doctorId = e.doctorId;
      _dayBefore = e.remindDayBefore;
      _onDay = e.remindOnDay;
      _custom = e.customReminderAt;
    } else {
      _reason = TextEditingController();
      _clinic = TextEditingController();
      _location = TextEditingController();
      _notes = TextEditingController();
      _date = DateTime(base.year, base.month, base.day);
      _doctorId = widget.doctorId ?? (widget.doctors.length == 1 ? widget.doctors.first.id : null);
    }
  }

  @override
  void dispose() {
    for (final c in [_reason, _clinic, _location, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickCustom() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: _custom ?? _date,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_custom ?? DateTime(now.year, now.month, now.day, 9)),
    );
    if (time == null || !mounted) return;
    setState(() => _custom = DateTime(day.year, day.month, day.day, time.hour, time.minute));
  }

  AppointmentDraft _draft() => AppointmentDraft(
        visitDate: _date,
        visitTime: _time,
        reason: _reason.text,
        clinic: _clinic.text,
        location: _location.text,
        notes: _notes.text,
        remindDayBefore: _dayBefore,
        remindOnDay: _onDay,
        customReminderAt: _custom,
        status: widget.mode == AppointmentSheetMode.reschedule ? 'scheduled' : null,
      );

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final doctorId = _doctorId;
    if (doctorId == null) {
      setState(() => _error = 'Please choose a doctor.');
      return;
    }
    if (_withFollowUp && _followDate != null && _followDate!.isBefore(_date)) {
      setState(() => _error = 'The follow-up date cannot be before the appointment date.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final AppointmentRecord saved;
      if (_isFollowUp) {
        saved = await widget.service.createFollowUp(_e!.id, _draft());
      } else if (_isEdit) {
        saved = await widget.service.updateAppointment(_e!.id, _draft());
      } else {
        saved = await widget.service.createAppointment(doctorId, _draft());
        if (_withFollowUp && _followDate != null) {
          await widget.service.createFollowUp(
            saved.id,
            AppointmentDraft(
              visitDate: _followDate!,
              visitTime: _followTime,
              reason: 'Follow-up',
              clinic: _clinic.text,
              location: _location.text,
              remindDayBefore: _dayBefore,
              remindOnDay: _onDay,
            ),
          );
        }
      }
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String get _title {
    switch (widget.mode) {
      case AppointmentSheetMode.add:
        return 'New appointment';
      case AppointmentSheetMode.edit:
        return 'Edit appointment';
      case AppointmentSheetMode.reschedule:
        return 'Reschedule appointment';
      case AppointmentSheetMode.followUp:
        return 'Schedule follow-up';
    }
  }

  @override
  Widget build(BuildContext context) {
    final needsDoctor = widget.mode == AppointmentSheetMode.add && widget.doctorId == null;
    return SheetScaffold(
      title: _title,
      subtitle: _isFollowUp
          ? 'The next visit with ${_e?.doctorName ?? 'this doctor'}.'
          : 'Save the date, place and reminders so you never miss a visit.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (needsDoctor) ...[
              DropdownButtonFormField<int?>(
                initialValue: widget.doctors.any((d) => d.id == _doctorId) ? _doctorId : null,
                isExpanded: true,
                decoration: sheetFieldDecoration('Doctor'),
                items: [
                  for (final d in widget.doctors) DropdownMenuItem<int?>(value: d.id, child: Text(d.name)),
                ],
                onChanged: (v) => setState(() => _doctorId = v),
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: DateInputField(
                    label: _isFollowUp ? 'Follow-up date' : 'Date',
                    value: _date,
                    onChanged: (d) {
                      if (d != null) setState(() => _date = d);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(flex: 2, child: TimeInputField(label: 'Time', value: _time, onChanged: (t) => setState(() => _time = t))),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _reason,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Purpose (optional)', hint: 'e.g. Review treatment'),
              validator: (v) => optionalText(v, max: 160),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _clinic,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Clinic or hospital (optional)'),
              validator: (v) => optionalText(v, max: 160),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _location,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: sheetFieldDecoration('Location (optional)', hint: 'Address, floor, room...'),
              validator: (v) => optionalText(v),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notes,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: sheetFieldDecoration('Notes (optional)', hint: "Questions to ask, doctor's advice..."),
              validator: (v) => optionalText(v, max: 1000),
            ),
            const SizedBox(height: 16),
            const ChipGroupLabel('Reminders'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text('The day before (9:00 AM)', style: AppTextStyles.interText(size: 14.5, color: AppColors.inkPlum)),
              value: _dayBefore,
              onChanged: (v) => setState(() => _dayBefore = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text('On the day (8:00 AM)', style: AppTextStyles.interText(size: 14.5, color: AppColors.inkPlum)),
              value: _onDay,
              onChanged: (v) => setState(() => _onDay = v),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.alarm_add_rounded, color: AppColors.cerulean),
              title: Text(
                _custom == null
                    ? 'Add a custom reminder'
                    : 'Custom: ${DateLabels.shortDate(_custom!)} ${DateLabels.clock12(_custom!.hour, _custom!.minute)}',
                style: AppTextStyles.interText(size: 14.5, color: AppColors.inkPlum),
              ),
              trailing: _custom == null
                  ? null
                  : IconButton(
                      tooltip: 'Remove custom reminder',
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: () => setState(() => _custom = null),
                    ),
              onTap: _pickCustom,
            ),
            if (widget.mode == AppointmentSheetMode.add) ...[
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text('Also schedule a follow-up', style: AppTextStyles.interText(size: 14.5, color: AppColors.inkPlum)),
                subtitle: const Text('Creates a linked appointment with the same reminders.'),
                value: _withFollowUp,
                onChanged: (v) => setState(() {
                  _withFollowUp = v;
                  _followDate ??= _date.add(const Duration(days: 14));
                }),
              ),
              if (_withFollowUp)
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: DateInputField(
                        label: 'Follow-up date',
                        value: _followDate,
                        onChanged: (d) => setState(() => _followDate = d),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(flex: 2, child: TimeInputField(label: 'Time', value: _followTime, onChanged: (t) => setState(() => _followTime = t))),
                  ],
                ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: AppTextStyles.errorText),
            ],
            const SizedBox(height: 20),
            SheetPrimaryButton(
              label: _saving ? 'Saving...' : (_isEdit ? 'Save changes' : (_isFollowUp ? 'Schedule follow-up' : 'Save appointment')),
              onPressed: _saving ? () {} : _save,
            ),
          ],
        ),
      ),
    );
  }
}
