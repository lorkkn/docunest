import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/auth_repository.dart';

// Events

sealed class LoginEvent {
  const LoginEvent();
}

final class LoginSubmitted extends LoginEvent {
  final String email;
  final String password;

  const LoginSubmitted({required this.email, required this.password});
}

// States

sealed class LoginState {
  const LoginState();
}

final class LoginInitial extends LoginState {
  const LoginInitial();
}

final class LoginLoading extends LoginState {
  const LoginLoading();
}

/// Sign-in succeeded; `AuthBloc` switches the app to the home shell.
final class LoginSuccess extends LoginState {
  const LoginSuccess();
}

final class LoginFailure extends LoginState {
  final String message;

  const LoginFailure(this.message);
}

class LoginBloc extends Bloc<LoginEvent, LoginState> {
  final AuthRepository _authRepository;

  LoginBloc(this._authRepository) : super(const LoginInitial()) {
    on<LoginSubmitted>(_onSubmitted);
  }

  Future<void> _onSubmitted(
    LoginSubmitted event,
    Emitter<LoginState> emit,
  ) async {
    if (state is LoginLoading) return; // block repeated submits
    emit(const LoginLoading());
    try {
      await _authRepository.signIn(
        email: event.email,
        password: event.password,
      );
      emit(const LoginSuccess());
    } on AuthException catch (e) {
      emit(LoginFailure(e.message));
    } catch (_) {
      emit(const LoginFailure('Could not sign in. Please try again.'));
    }
  }
}
