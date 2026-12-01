import 'dart:typed_data';

import 'api_service.dart';

/// OPTIONAL helper for prescriptions that on-device OCR could not read.
///
/// Design rules:
///  * It is never required: scanning works fully without it.
///  * It is only used after the user explicitly agrees to send the image
///    (see the consent dialog in the scanner screen).
///  * There are no API keys in the app. A provider, if the server owner sets one
///    up, runs on the SERVER (backend/app/services/ai_vision.py).
///  * It returns TEXT only. That text goes through the same parser and the same
///    review screen as OCR text, so AI output is never trusted automatically.
abstract class PrescriptionAiAssistant {
  /// Name shown in the consent dialog, e.g. "the server's AI provider".
  String get label;

  Future<bool> isAvailable();

  /// Sends the image to the provider and returns the text it read.
  Future<String> extractText(Uint8List imageBytes, String filename);
}

/// Talks to the DoseCare backend, which holds any provider and its API key.
/// Reports "not available" when the server has no provider configured.
class BackendAiAssistant implements PrescriptionAiAssistant {
  final ApiService _api;
  BackendAiAssistant({ApiService? api}) : _api = api ?? ApiService();

  @override
  String get label => 'the AI provider configured on your DoseCare server';

  @override
  Future<bool> isAvailable() async {
    try {
      final response = await _api.send('GET', '/prescription-scan/ai-status');
      return response.body['available'] == true;
    } on ApiException {
      return false;
    }
  }

  @override
  Future<String> extractText(Uint8List imageBytes, String filename) async {
    final response = await _api.upload('POST', '/prescription-scan/ai-text', bytes: imageBytes, query: {'filename': filename});
    return (response.body['text'] as String?) ?? '';
  }
}
