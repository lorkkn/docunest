typedef FormFieldValidatorFn = String? Function(String? value);

/// Shared form validators (return an error message or null when valid).
class Validators {
  Validators._();

  /// Password policy from the lab 2 spec (FR 4.1.7):
  /// at least 8 characters, containing both letters and digits.
  static const String passwordHint =
      'Use 8+ characters with letters and numbers.';

  static String? newPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter a password';
    }
    if (value.length < 8) {
      return 'Password must be at least 8 characters';
    }
    if (!RegExp(r'[A-Za-z]').hasMatch(value) ||
        !RegExp(r'\d').hasMatch(value)) {
      return 'Password must contain letters and numbers';
    }
    return null;
  }

  static final _emailPattern = RegExp(r'^[\w\-.+]+@([\w-]+\.)+[\w-]{2,}$');

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your email';
    }
    if (!_emailPattern.hasMatch(value.trim())) {
      return 'Please enter a valid email address';
    }
    return null;
  }

  static String? fullName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your name';
    }
    if (value.trim().length < 2) {
      return 'Name must be at least 2 characters';
    }
    return null;
  }

  /// Generic "field must not be empty" validator.
  static FormFieldValidatorFn required(String message) =>
      (value) => (value == null || value.trim().isEmpty) ? message : null;

  /// For sign-in only checks presence: the actual password check is done by
  /// Firebase, and older accounts may have passwords created under a laxer rule.
  static String? existingPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter your password';
    }
    return null;
  }
}
