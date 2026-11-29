import 'package:firebase_auth/firebase_auth.dart';

/// Error with a user-friendly message, thrown by [AuthRepository].
class AuthException implements Exception {
  final String message;

  /// True for Firebase `requires-recent-login`: the user must sign in again.
  final bool requiresRecentLogin;

  const AuthException(this.message, {this.requiresRecentLogin = false});

  @override
  String toString() => message;
}

/// Authentication and profile operations used by the BLoCs.
abstract interface class AuthRepository {
  User? get currentUser;

  /// Emits on sign-in and sign-out (also once the saved session is restored).
  Stream<User?> get authStateChanges;

  /// Like [authStateChanges] but also emits on profile changes (name, photo).
  Stream<User?> get userChanges;

  Future<void> signUp({
    required String email,
    required String password,
    String? displayName,
  });

  Future<void> signIn({required String email, required String password});

  Future<void> signOut();

  Future<void> sendPasswordResetEmail(String email);

  Future<void> updateProfile({String? displayName, String? photoURL});

  Future<void> updatePassword(String newPassword);
}

/// [AuthRepository] backed by Firebase Authentication.
class FirebaseAuthRepository implements AuthRepository {
  final FirebaseAuth _firebaseAuth;

  FirebaseAuthRepository({FirebaseAuth? firebaseAuth})
    : _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance;

  @override
  User? get currentUser => _firebaseAuth.currentUser;

  @override
  Stream<User?> get authStateChanges => _firebaseAuth.authStateChanges();

  @override
  Stream<User?> get userChanges => _firebaseAuth.userChanges();

  @override
  Future<void> signUp({
    required String email,
    required String password,
    String? displayName,
  }) async {
    try {
      final credential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      if (displayName != null) {
        await credential.user?.updateDisplayName(displayName);
        await credential.user?.reload();
      }
    } on FirebaseAuthException catch (e) {
      throw _mapException(e);
    }
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    try {
      await _firebaseAuth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw _mapException(e);
    }
  }

  @override
  Future<void> signOut() => _firebaseAuth.signOut();

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _firebaseAuth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw _mapException(e);
    }
  }

  @override
  Future<void> updateProfile({String? displayName, String? photoURL}) async {
    final user = _requireUser();
    try {
      if (displayName != null) await user.updateDisplayName(displayName);
      if (photoURL != null) await user.updatePhotoURL(photoURL);
      await user.reload();
    } on FirebaseAuthException catch (e) {
      throw _mapException(e);
    }
  }

  @override
  Future<void> updatePassword(String newPassword) async {
    final user = _requireUser();
    try {
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      throw _mapException(e);
    }
  }

  User _requireUser() {
    final user = _firebaseAuth.currentUser;
    if (user == null) {
      throw const AuthException('You are signed out. Please sign in again.');
    }
    return user;
  }

  AuthException _mapException(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return const AuthException('No user found with this email address.');
      case 'wrong-password':
      case 'invalid-credential':
        return const AuthException(
          'Incorrect email or password. Please try again.',
        );
      case 'email-already-in-use':
        return const AuthException(
          'An account with this email address already exists.',
        );
      case 'invalid-email':
        return const AuthException('The email address format is invalid.');
      case 'weak-password':
        return const AuthException(
          'The password is too weak. Use 8+ characters with letters and numbers.',
        );
      case 'user-disabled':
        return const AuthException('This user account has been disabled.');
      case 'too-many-requests':
        return const AuthException(
          'Too many attempts. Please try again later.',
        );
      case 'requires-recent-login':
        return const AuthException(
          'For security, please sign out and sign in again, then retry.',
          requiresRecentLogin: true,
        );
      case 'network-request-failed':
        return const AuthException(
          'Network error. Please check your internet connection.',
        );
      default:
        return AuthException(
          e.message ?? 'An authentication error occurred. Please try again.',
        );
    }
  }
}
