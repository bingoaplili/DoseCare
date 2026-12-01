
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../services/api_service.dart';
import '../../services/drug_service.dart';
import '../../services/ocr_service.dart';
import '../../state/care_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/app_copy.dart';
import '../../widgets/app_button.dart';
import '../../widgets/dashboard/dashboard_card.dart';
import '../../widgets/record_card.dart';
import '../../widgets/sub_page.dart';
import '../prescriptions/prescription_entry_screen.dart';
import 'scan_review_screen.dart';

bool get _canUseCamera =>
    !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

/// Step 1 of prescription scanning: take or choose a photo, read it on the
/// device (OCR), structure the text, then open the review screen.
/// Nothing is created until the user confirms on the review screen.
class PrescriptionScannerScreen extends StatefulWidget {
  final CareController care;
  const PrescriptionScannerScreen({super.key, required this.care});

  @override
  State<PrescriptionScannerScreen> createState() => _PrescriptionScannerScreenState();
}

class _PrescriptionScannerScreenState extends State<PrescriptionScannerScreen> {
  final PrescriptionOcr _ocr = MlKitPrescriptionOcr();
  final _drugs = DrugService();

  Uint8List? _bytes;
  String _filename = 'prescription.jpg';
  String _rawText = '';
  String? _stage; // non-null while working
  String? _problem;
@override
  void dispose() {
    _ocr.dispose();
    super.dispose();
  }

  bool get _busy => _stage != null;

  Future<void> _pick(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(source: source, maxWidth: 2600, imageQuality: 90);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _bytes = bytes;
        _filename = picked.name;
        _problem = null;
        _rawText = '';
      });
      await _readAndParse(picked.path);
    } catch (e) {
      if (kDebugMode) debugPrint('[scanner] pick failed: $e');
      if (mounted) setState(() => _problem = "We couldn't open that photo. Please try another one.");
    }
  }

  Future<void> _readAndParse(String path) async {
    // PaddleOCR on the DoseCare server is the primary English OCR engine.
    await _readOnServer(path);
  }

  /// Primary OCR: PaddleOCR on the user's own backend.
  /// If the server cannot read the image, fall back to on-device ML Kit.
  Future<void> _readOnServer([String? imagePath]) async {
    final bytes = _bytes;
    if (bytes == null) return;

    if (mounted) {
      setState(() {
        _stage = 'Reading English prescription with PaddleOCR…';
        _problem = null;
      });
    }

    try {
      final result = await ServerPaddleOcr().read(bytes, _filename);
      if (!mounted) return;

      if (result.available && result.text.trim().isNotEmpty) {
        _rawText = result.text;
        await _parse(result.text, serverRead: true);
        return;
      }

      if (imagePath != null) {
        await _readOnDevice(imagePath);
      } else {
        setState(() {
          _stage = null;
          _problem = 'PaddleOCR could not read this photo. Please try a clearer image or enter the prescription manually. ${result.message}';
        });
      }
    } on ApiException catch (e) {
      if (imagePath != null) {
        await _readOnDevice(imagePath);
      } else if (mounted) {
        setState(() {
          _stage = null;
          _problem = e.message;
        });
      }
    }
  }

  Future<void> _readOnDevice(String path) async {
    if (mounted) {
      setState(() => _stage = 'Trying on-device English recognition…');
    }
    try {
      final text = await _ocr.readText(path);
      if (!mounted) return;

      if (text.trim().isEmpty) {
        setState(() {
          _stage = null;
          _problem = 'No readable text was found. Try a clearer photo or enter the prescription manually.';
        });
        return;
      }

      _rawText = text;
      await _parse(text, serverRead: true);
    } catch (e) {
      if (kDebugMode) debugPrint('[scanner] on-device OCR fallback failed: $e');
      if (mounted) {
        setState(() {
          _stage = null;
          _problem = 'Neither PaddleOCR nor on-device recognition could read this photo. Please enter the prescription manually.';
        });
      }
    }
  }

  Future<void> _parse(String text, {bool serverRead = false}) async {
    if (mounted) setState(() => _stage = 'Looking up the medicines…');
    try {
      final result = await _drugs.parseScanText(text);
      if (!mounted) return;
      setState(() => _stage = null);
      if (result.items.isEmpty && !serverRead && _bytes != null) {
        await _readOnServer(); // the phone found no medicines: try the second engine once
        return;
      }
      if (result.items.isEmpty) {
        setState(() => _problem = "DoseCare couldn't find any medicines in the text it read. "
            'Handwriting is often not readable by OCR. You can retry with a clearer photo or enter the medicines manually.');
        return;
      }
      final created = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => ScanReviewScreen(
            care: widget.care,
            result: result,
            rawText: text,
            imageBytes: _bytes,
            imageName: _filename,
          ),
        ),
      );
      if (created == true && mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _stage = null;
          _problem = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _stage = null;
          _problem = AppCopy.requestFailed;
        });
      }
    }
  }
void _manual() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => PrescriptionEntryScreen(care: widget.care)));
  }

  @override
  Widget build(BuildContext context) {
    return SubPage(
      title: 'Scan Prescription',
      children: [
        DashboardCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(color: AppColors.plum, borderRadius: BorderRadius.circular(16)),
                    child: const Icon(Icons.document_scanner_outlined, color: AppColors.popcorn),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text('Photograph or upload a prescription',
                        style: AppTextStyles.jakarta(size: 17, weight: FontWeight.w700, color: AppColors.plum)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'The text is read on your phone. Only that text (not the photo) is sent to your DoseCare server to find '
                'medicines. You review and correct everything before anything is saved.',
                style: AppTextStyles.interText(size: 13.5, height: 1.45),
              ),
              const SizedBox(height: 8),
              Text(
                'Printed prescriptions work best. Handwriting, especially in Bengali, is often not readable.',
                style: AppTextStyles.interText(size: 13.5, height: 1.45, color: AppColors.warning),
              ),
              const SizedBox(height: 16),
              if (_canUseCamera) ...[
                AppButton(label: 'Take a photo', trailingIcon: Icons.photo_camera_outlined, onPressed: _busy ? null : () => _pick(ImageSource.camera)),
                const SizedBox(height: 10),
              ],
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _pick(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Choose from gallery'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.plum,
                  side: const BorderSide(color: AppColors.hairline),
                  minimumSize: const Size.fromHeight(52),
                  shape: const StadiumBorder(),
                ),
              ),
            ],
          ),
        ),
        if (_bytes != null) ...[
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.memory(_bytes!, height: 180, width: double.infinity, fit: BoxFit.cover),
          ),
        ],
        if (_bytes != null && !_busy)
          TextButton.icon(
            onPressed: () => _readOnServer(),
            icon: const Icon(Icons.translate_rounded, size: 18),
            label: const Text('Read again with Bengali + English'),
          ),
        if (_busy) ...[
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4)),
              const SizedBox(width: 12),
              Flexible(child: Text(_stage!, style: AppTextStyles.interText(size: 14, color: AppColors.inkPlum))),
            ],
          ),
        ],
        if (_problem != null && !_busy) ...[
          const SizedBox(height: 16),
          RecordCard(icon: Icons.info_outline_rounded, title: "Couldn't read this prescription", subtitle: _problem),
          const SizedBox(height: 12),
          if (_rawText.trim().isNotEmpty)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('Show the text that was read', style: AppTextStyles.jakarta(size: 14, color: AppColors.plum)),
              children: [Align(alignment: Alignment.centerLeft, child: SelectableText(_rawText, style: AppTextStyles.interText(size: 13)))],
            ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _manual,
            icon: const Icon(Icons.edit_note_rounded),
            label: const Text('Enter manually instead'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.plum,
              side: const BorderSide(color: AppColors.hairline),
              minimumSize: const Size.fromHeight(50),
              shape: const StadiumBorder(),
            ),
          ),
        ],
      ],
    );
  }
}
