import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../utils/app_copy.dart';

/// Low-level HTTP client for talking to the DoseCare FastAPI backend.
/// AuthService (and later services) call this instead of using `http`
/// directly, so the base URL and error handling live in one place.
class ApiService {
  /// Change this if your backend runs somewhere other than the default dev
  /// setup, e.g. by running with:
  ///   flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000
  /// Defaults to the Android emulator's special address for the host
  /// machine's localhost (10.0.2.2). See the Week 3 report for the
  /// value to use on iOS simulator, desktop, or a physical device.
  static const String _baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  /// Technical details go to the debug console only, never to the UI.
  void _log(Object error) {
    if (kDebugMode) debugPrint('[ApiService] $error');
  }

  Future<ApiResponse> post(String path, Map<String, dynamic> body) async {
    try {
      final response = await http
          .post(
            _uri(path),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));
      return ApiResponse(
        statusCode: response.statusCode,
        body: response.body.isNotEmpty
            ? jsonDecode(response.body) as Map<String, dynamic>
            : <String, dynamic>{},
      );
    } on SocketException catch (e) {
      _log(e);
      throw ApiException(AppCopy.connectionUnavailable);
    } on TimeoutException catch (e) {
      _log(e);
      throw ApiException(AppCopy.connectionUnavailable);
    } on http.ClientException catch (e) {
      _log(e);
      throw ApiException(AppCopy.connectionUnavailable);
    } on HttpException catch (e) {
      _log(e);
      throw ApiException(AppCopy.connectionUnavailable);
    } on FormatException catch (e) {
      _log(e);
      throw ApiException(AppCopy.requestFailed);
    } catch (e) {
      _log(e);
      throw ApiException(AppCopy.requestFailed);
    }
  }
}

class ApiResponse {
  final int statusCode;
  final Map<String, dynamic> body;

  ApiResponse({required this.statusCode, required this.body});

  bool get isSuccess => statusCode >= 200 && statusCode < 300;
}

/// A friendly, user-facing error. Screens should catch this and show
/// [message] directly instead of a raw exception.
class ApiException implements Exception {
  final String message;
  ApiException(this.message);

  @override
  String toString() => message;
}
