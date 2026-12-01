import 'dart:typed_data';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'api_service.dart';

/// Reads text from a prescription photo.
///
/// Implementations run ON THE DEVICE: the photo never leaves the phone during
/// OCR. Another engine can be swapped in later by implementing this interface.
abstract class PrescriptionOcr {
  /// Returns the recognised text, one visual line per row (empty if nothing was found).
  Future<String> readText(String imagePath);
  void dispose();
}

/// Google ML Kit text recognition (on-device, Latin script).
///
/// Limits worth knowing: ML Kit reads printed English/Latin text well, handwriting
/// poorly, and does not support Bengali script. Doctors' handwriting is often
/// unreadable, which is why every result is reviewed by the user.
class MlKitPrescriptionOcr implements PrescriptionOcr {
  final TextRecognizer _recognizer = TextRecognizer(script: TextRecognitionScript.latin);

  @override
  Future<String> readText(String imagePath) async {
    final result = await _recognizer.processImage(InputImage.fromFilePath(imagePath));
    final lines = <String>[
      for (final block in result.blocks)
        for (final line in block.lines) line.text.trim(),
    ];
    return lines.where((l) => l.isNotEmpty).join('\n');
  }

  @override
  void dispose() => _recognizer.close();
}

class ServerOcrResult {
  final bool available;
  final String text;
  final double? confidence; // 0-100
  final bool hasBengaliText;
  final String message;
  final String engine;

  const ServerOcrResult({
    required this.available,
    required this.text,
    required this.confidence,
    required this.hasBengaliText,
    required this.message,
    this.engine = 'PaddleOCR',
  });
}

/// PaddleOCR English recognition on your own DoseCare backend.
/// Tesseract is retained server-side as a fallback. Every result goes through review.
class ServerPaddleOcr {
  final ApiService _api;
  ServerPaddleOcr({ApiService? api}) : _api = api ?? ApiService();

  Future<ServerOcrResult> read(Uint8List bytes, String filename) async {
    final response = await _api.upload('POST', '/prescription-scan/ocr', bytes: bytes, query: {'filename': filename});
    final body = response.body;
    return ServerOcrResult(
      available: body['available'] == true,
      text: (body['text'] as String?) ?? '',
      confidence: (body['confidence'] as num?)?.toDouble(),
      hasBengaliText: body['has_bengali_text'] == true,
      message: (body['message'] as String?) ?? '',
      engine: (body['engine'] as String?) ?? 'PaddleOCR',
    );
  }
}
