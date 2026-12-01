import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../../services/dose_notification_actions.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

/// The medicine alarm. It alternates a loud alarm sound (about 6 seconds) with a spoken reminder,
/// never both at once, until the user presses STOP. STOP only silences it: nothing is marked as
/// taken until the user presses "Taken". The medicine name is always the ACTIVE one (the brand the
/// patient bought, or the prescribed name when none was recorded).
class AlarmScreen extends StatefulWidget {
  final DosePayload payload;
  final bool playSound;
  const AlarmScreen({super.key, required this.payload, required this.playSound});

  @override
  State<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends State<AlarmScreen> {
  final FlutterTts _tts = FlutterTts();
  bool _ringing = false;
  bool _saving = false;
  String? _message;

  String get _spoken {
    final p = widget.payload;
    final strength = p.strength != null &&
            p.strength!.trim().isNotEmpty &&
            !p.label.toLowerCase().contains(p.strength!.trim().toLowerCase())
        ? ' ${p.strength!.trim()}'
        : '';
    final food = switch (p.foodInstruction) {
      'before_food' => ' Take it before food.',
      'after_food' => ' Take it after food.',
      'with_food' => ' Take it with food.',
      _ => '',
    };
    final time = p.timeLabel == null ? '' : ' Your scheduled time is ${p.timeLabel}.';
    return "It's time to take ${p.label}$strength.$food$time";
  }

  @override
  void initState() {
    super.initState();
    _ringing = true;
    _speakOnly();
  }

  Future<void> _speakOnly() async {
    try {
      await _tts.setSharedInstance(true);
      await _tts.setIosAudioCategory(
        IosTextToSpeechAudioCategory.playback,
        [],
        IosTextToSpeechAudioMode.spokenAudio,
      );
      await _tts.setLanguage('en-US');
      await _tts.setVolume(1.0);
      await _tts.setSpeechRate(0.48);
      await _tts.setPitch(1.0);
      await _tts.awaitSpeakCompletion(true);

      for (var repeat = 0; repeat < 4 && _ringing && mounted; repeat++) {
        await _tts.speak(_spoken);
        if (repeat < 3 && _ringing && mounted) {
          await Future.delayed(const Duration(seconds: 2));
        }
      }

      if (_ringing && mounted) {
        _ringing = false;
        setState(() {});
      }
    } catch (error, stackTrace) {
      debugPrint('DoseCare TTS error: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (_ringing && mounted) {
        _ringing = false;
        setState(() {});
      }
    }
  }

  Future<void> _silence() async {
    _ringing = false;
    try {
      await _tts.stop();
    } catch (_) {}
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ringing = false;
    _tts.stop();
    super.dispose();
  }

  Future<void> _act(String status) async {
    await _silence();
    setState(() {
      _saving = true;
      _message = null;
    });
    final ok = await recordDoseAction(widget.payload, status);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _saving = false;
        _message = 'Could not save that. Check your connection and try again.';
      });
    }
  }

  Future<void> _snooze() async {
    await _silence();
    await scheduleSnooze(widget.payload, null);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.payload;
    return Scaffold(
      backgroundColor: AppColors.plum,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Icon(_ringing ? Icons.alarm_on_rounded : Icons.medication_rounded, size: 72, color: AppColors.popcorn),
              const SizedBox(height: 20),
              Text('Time to take your', textAlign: TextAlign.center, style: AppTextStyles.interText(size: 16, color: AppColors.popcorn)),
              const SizedBox(height: 6),
              Text(p.label, textAlign: TextAlign.center, style: AppTextStyles.jakarta(size: 32, color: Colors.white)),
              if (p.timeLabel != null) ...[
                const SizedBox(height: 6),
                Text('Scheduled for ${p.timeLabel}', textAlign: TextAlign.center, style: AppTextStyles.interText(size: 15, color: AppColors.popcorn)),
              ],
              const Spacer(),
              if (_ringing)
                SizedBox(
                  height: 64,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
                    onPressed: _silence,
                    child: const Text('STOP', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
                  ),
                )
              else ...[
                Text('Have you taken your medicine?', textAlign: TextAlign.center, style: AppTextStyles.jakarta(size: 18, color: Colors.white)),
                const SizedBox(height: 14),
                SizedBox(
                  height: 56,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.success, foregroundColor: Colors.white),
                    onPressed: _saving ? null : () => _act('taken'),
                    child: const Text('Taken'),
                  ),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
                      onPressed: _saving ? null : _snooze,
                      child: const Text('Snooze 10 min'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
                      onPressed: _saving ? null : () => _act('skipped'),
                      child: const Text('Skip'),
                    ),
                  ),
                ]),
              ],
              if (_message != null) ...[
                const SizedBox(height: 12),
                Text(_message!, textAlign: TextAlign.center, style: AppTextStyles.interText(size: 13, color: AppColors.popcorn)),
              ],
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text('Close', style: AppTextStyles.interText(size: 13, color: AppColors.popcorn)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
