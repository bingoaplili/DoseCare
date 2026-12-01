import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../utils/app_copy.dart';
import 'token_storage.dart';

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
    defaultValue: 'http://172.20.10.3:8000',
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

  /// Authenticated request (Weeks 5-6 endpoints). Sends the saved login
  /// token, and throws an [ApiException] with a friendly message for any
  /// non-2xx response, so callers only handle the success case.
  ///
  /// [method] is GET, POST, PUT, PATCH or DELETE.
  Future<ApiResponse> send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
  }) async {
    final token = await TokenStorage().readToken();
    if (token == null || token.isEmpty) {
      throw ApiException(AppCopy.sessionExpired, statusCode: 401);
    }

    final uri = _uri(path).replace(queryParameters: query);
    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };

    try {
      final http.Response response;
      switch (method) {
        case 'GET':
          response = await http.get(uri, headers: headers);
          break;
        case 'PUT':
          response = await http.put(uri, headers: headers, body: jsonEncode(body ?? {}));
          break;
        case 'PATCH':
          response = await http.patch(uri, headers: headers, body: jsonEncode(body ?? {}));
          break;
        case 'DELETE':
          response = await http.delete(uri, headers: headers);
          break;
        default:
          response = await http.post(uri, headers: headers, body: jsonEncode(body ?? {}));
      }
      final decoded = response.body.isNotEmpty ? jsonDecode(response.body) : null;
      final result = ApiResponse(
        statusCode: response.statusCode,
        body: decoded is Map<String, dynamic> ? decoded : <String, dynamic>{},
        data: decoded,
      );
      if (!result.isSuccess) {
        throw ApiException(_messageFor(result), statusCode: result.statusCode);
      }
      return result;
    } on ApiException {
      rethrow;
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

  /// Sends raw file bytes as the request body (used for photo / PDF uploads;
  /// the backend reads the original name from `?filename=`). Returns the
  /// decoded JSON response, and throws a friendly [ApiException] on failure.
  Future<ApiResponse> upload(
    String method,
    String path, {
    required Uint8List bytes,
    Map<String, String>? query,
  }) async {
    final token = await TokenStorage().readToken();
    if (token == null || token.isEmpty) {
      throw ApiException(AppCopy.sessionExpired, statusCode: 401);
    }
    final uri = _uri(path).replace(queryParameters: query);
    final headers = {
      'Content-Type': 'application/octet-stream',
      'Authorization': 'Bearer $token',
    };
    try {
      final response = method == 'PUT'
          ? await http.put(uri, headers: headers, body: bytes).timeout(const Duration(seconds: 60))
          : await http.post(uri, headers: headers, body: bytes).timeout(const Duration(seconds: 60));
      final decoded = response.body.isNotEmpty ? jsonDecode(response.body) : null;
      final result = ApiResponse(
        statusCode: response.statusCode,
        body: decoded is Map<String, dynamic> ? decoded : <String, dynamic>{},
        data: decoded,
      );
      if (!result.isSuccess) {
        throw ApiException(_messageFor(result), statusCode: result.statusCode);
      }
      return result;
    } on ApiException {
      rethrow;
    } on SocketException catch (e) {
      _log(e);
      throw ApiException(AppCopy.connectionUnavailable);
    } on TimeoutException catch (e) {
      _log(e);
      throw ApiException(AppCopy.connectionUnavailable);
    } on http.ClientException catch (e) {
      _log(e);
      throw ApiException(AppCopy.connectionUnavailable);
    } catch (e) {
      _log(e);
      throw ApiException(AppCopy.requestFailed);
    }
  }

  /// Downloads a protected file (an attached photo, PDF or lab report).
  Future<Uint8List> download(String path) async {
    final token = await TokenStorage().readToken();
    if (token == null || token.isEmpty) {
      throw ApiException(AppCopy.sessionExpired, statusCode: 401);
    }
    try {
      final response = await http
          .get(_uri(path), headers: {'Authorization': 'Bearer $token'})
          .timeout(const Duration(seconds: 60));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        Object? decoded;
        try {
          decoded = response.body.isNotEmpty ? jsonDecode(response.body) : null;
        } catch (_) {}
        throw ApiException(
          _messageFor(ApiResponse(
            statusCode: response.statusCode,
            body: decoded is Map<String, dynamic> ? decoded : <String, dynamic>{},
          )),
          statusCode: response.statusCode,
        );
      }
      return response.bodyBytes;
    } on ApiException {
      rethrow;
    } on SocketException catch (e) {
      _log(e);
      throw ApiException(AppCopy.connectionUnavailable);
    } on TimeoutException catch (e) {
      _log(e);
      throw ApiException(AppCopy.connectionUnavailable);
    } on http.ClientException catch (e) {
      _log(e);
      throw ApiException(AppCopy.connectionUnavailable);
    } catch (e) {
      _log(e);
      throw ApiException(AppCopy.requestFailed);
    }
  }

  /// Friendly text for a failed response. Short messages written for users
  /// by our own backend (400/404/409) are shown; everything else maps to
  /// standard wording so raw server text never reaches the screen.
  String _messageFor(ApiResponse response) {
    final detail = response.body['detail'];
    switch (response.statusCode) {
      case 401:
        return AppCopy.sessionExpired;
      case 400:
      case 404:
      case 409:
      case 413:
      case 415:
        if (detail is String && detail.isNotEmpty && detail != 'Not Found') return detail;
        return AppCopy.requestFailed;
      case 422:
        return AppCopy.reviewInput;
      default:
        return response.statusCode >= 500 ? AppCopy.serviceUnavailable : AppCopy.requestFailed;
    }
  }
}

class ApiResponse {
  final int statusCode;
  final Map<String, dynamic> body;

  /// The decoded JSON exactly as received. Use this for endpoints that
  /// return a list (for which [body] is empty).
  final Object? data;

  ApiResponse({required this.statusCode, required this.body, this.data});

  bool get isSuccess => statusCode >= 200 && statusCode < 300;
}

/// A friendly, user-facing error. Screens should catch this and show
/// [message] directly instead of a raw exception.
class ApiException implements Exception {
  final String message;

  /// HTTP status when the error came from a server response (for example
  /// 401 when the saved login has expired). Null for network problems.
  final int? statusCode;

  ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}
