/// Shared user-facing messages, so wording stays identical everywhere.
/// Technical detail never goes here: it is written to the debug log only.
class AppCopy {
  AppCopy._();

  // Connection and server problems
  static const connectionUnavailable =
      'Connection temporarily unavailable. Please check your internet connection and try again.';
  static const requestFailed = "We couldn't complete your request. Please try again in a moment.";
  static const serviceUnavailable = 'DoseCare is temporarily unavailable. Please try again in a few minutes.';
  static const reviewInput = 'Please review the information entered and try again.';
  static const sessionExpired = 'Your session has expired. Please log in again.';

  // Authentication
  static const invalidCredentials = 'The email address or password is incorrect. Please try again.';
  static const emailAlreadyRegistered =
      'An account with this email address already exists. Please log in instead.';
  static const signInIncomplete = "We couldn't sign you in. Please try again in a moment.";
  static const accountCreated = 'Your account has been created. Please log in.';
}
