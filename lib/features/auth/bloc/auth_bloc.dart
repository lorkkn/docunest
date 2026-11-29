import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/auth_repository.dart';

// Events

sealed class AuthEvent {
  const AuthEvent();
}

/// Starts listening to the Firebase session (restores it after a restart).
final class AuthStarted extends AuthEvent {
  const AuthStarted();
}

final class AuthSignOutRequested extends AuthEvent {
  const AuthSignOutRequested();
}

// States

sealed class AuthState {
  const AuthState();
}

/// The saved session has not been restored yet.
final class AuthUnknown extends AuthState {
  const AuthUnknown();
}

final class AuthAuthenticated extends AuthState {
  final User user;

  const AuthAuthenticated(this.user);
}

final class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated();
}

/// App-level session state: decides between the login flow and the app.
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository _authRepository;

  AuthBloc(this._authRepository) : super(const AuthUnknown()) {
    on<AuthStarted>(_onStarted);
    on<AuthSignOutRequested>((event, emit) => _authRepository.signOut());
  }

  Future<void> _onStarted(AuthStarted event, Emitter<AuthState> emit) {
    return emit.forEach<User?>(
      _authRepository.authStateChanges,
      onData: (user) =>
          user == null ? const AuthUnauthenticated() : AuthAuthenticated(user),
    );
  }
}
