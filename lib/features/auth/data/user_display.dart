import 'package:firebase_auth/firebase_auth.dart';

/// Helpers for showing the signed-in Firebase user in the UI.
extension UserDisplay on User? {
  /// Display name from Firebase, or the part of the email before "@".
  String get nameForDisplay {
    final name = this?.displayName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final email = this?.email;
    if (email != null && email.contains('@')) return email.split('@').first;
    return 'User';
  }

  /// First word of [nameForDisplay], used in greetings.
  String get firstName => nameForDisplay.split(' ').first;

  String get emailForDisplay => this?.email ?? '';

  /// Up to two uppercase initials for avatar placeholders.
  String get initials => initialsFrom(nameForDisplay);
}

String initialsFrom(String name) {
  final letters = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .map((part) => part[0])
      .take(2)
      .join()
      .toUpperCase();
  return letters.isEmpty ? 'DN' : letters;
}
