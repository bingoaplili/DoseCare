import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Persists the JWT auth token and a small cached copy of the logged-in
/// user's profile (id, full name, email — nothing sensitive) using
/// flutter_secure_storage (Android Keystore / iOS Keychain), so the app
/// can restore a session on restart without a plain-text SharedPreferences
/// file and without needing an extra "who am I" network call.
class TokenStorage {
  static const _tokenKey = 'dosecare_auth_token';
  static const _userKey = 'dosecare_cached_user';
  final _storage = const FlutterSecureStorage();

  Future<void> saveSession(String token, Map<String, dynamic> user) async {
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(key: _userKey, value: jsonEncode(user));
  }

  Future<String?> readToken() => _storage.read(key: _tokenKey);

  Future<Map<String, dynamic>?> readCachedUser() async {
    final raw = await _storage.read(key: _userKey);
    if (raw == null) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  Future<void> clearSession() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userKey);
  }
}
