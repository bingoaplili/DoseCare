/// Reusable form validators shared by the Register and Login screens.
/// Messages are short, polite and say exactly what to fix.
class Validators {
  Validators._();

  static const _defaultField = 'This field';

  static String? required(String? value, {String fieldName = _defaultField}) {
    if (value == null || value.trim().isEmpty) {
      return fieldName == _defaultField
          ? 'Please complete this field.'
          : 'Please enter your ${fieldName.toLowerCase()}.';
    }
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your email address.';
    }
    final emailRegex = RegExp(r'^[\w\.\-+]+@[\w\-]+\.[a-zA-Z]{2,}$');
    if (!emailRegex.hasMatch(value.trim())) {
      return 'Please enter a valid email address.';
    }
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your password.';
    }
    if (value.length < 8) {
      return 'Your password must be at least 8 characters.';
    }
    return null;
  }

  static String? confirmPassword(String? value, String originalPassword) {
    if (value == null || value.trim().isEmpty) {
      return 'Please confirm your password.';
    }
    if (value != originalPassword) {
      return "The passwords you entered don't match.";
    }
    return null;
  }

  static String? fullName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your full name.';
    }
    return null;
  }
}
