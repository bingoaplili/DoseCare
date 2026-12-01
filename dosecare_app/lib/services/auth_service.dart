import 'dose_notification_service.dart';
import '../models/user.dart';
import 'api_service.dart';
import 'token_storage.dart';
import '../utils/app_copy.dart';

/// Handles registration, login, logout, and restoring a session on app
/// start. Screens call AuthService; AuthService calls ApiService.
class AuthService {
  final ApiService _api = ApiService();
  final TokenStorage _tokenStorage = TokenStorage();

  Future<void> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final response = await _api.post('/auth/register', {
      'full_name': fullName,
      'email': email,
      'password': password,
    });

    if (response.isSuccess) {
      return;
    }
    throw ApiException(_extractErrorMessage(response));
  }

  Future<AppUser> login({
    required String email,
    required String password,
  }) async {
    final response = await _api.post('/auth/login', {
      'email': email,
      'password': password,
    });

    if (response.isSuccess) {
      final token = response.body['access_token'] as String?;
      final userJson = response.body['user'] as Map<String, dynamic>?;
      if (token == null || userJson == null) {
        throw ApiException(AppCopy.signInIncomplete);
      }
      await _tokenStorage.saveSession(token, userJson);
      return AppUser.fromJson(userJson);
    }
    throw ApiException(_extractErrorMessage(response));
  }

  Future<bool> isLoggedIn() async {
    final token = await _tokenStorage.readToken();
    return token != null && token.isNotEmpty;
  }

  /// Restores the logged-in user from the secure cache, if any, without
  /// making a network call. Returns null if no session is stored.
  Future<AppUser?> getCurrentUser() async {
    final loggedIn = await isLoggedIn();
    if (!loggedIn) return null;
    final cached = await _tokenStorage.readCachedUser();
    if (cached == null) return null;
    return AppUser.fromJson(cached);
  }

  Future<void> logout() async {
    try {
      await DoseNotificationService.instance.clearAll();
    } catch (_) {
      // never block logging out
    }
    await _tokenStorage.clearSession();
  }

  /// Maps an HTTP status to a friendly message. Raw server text is never
  /// shown to the user.
  String _extractErrorMessage(ApiResponse response) {
    switch (response.statusCode) {
      case 401:
        return AppCopy.invalidCredentials;
      case 409:
        return AppCopy.emailAlreadyRegistered;
      case 400:
      case 422:
        return AppCopy.reviewInput;
      default:
        return response.statusCode >= 500 ? AppCopy.serviceUnavailable : AppCopy.requestFailed;
    }
  }
}
