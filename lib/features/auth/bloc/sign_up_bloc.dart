import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/auth_repository.dart';

// Events

sealed class SignUpEvent {
  const SignUpEvent();
}

final class SignUpSubmitted extends SignUpEvent {
  final String name;
  final String email;
  final String password;

  const SignUpSubmitted({
    required this.name,
    required this.email,
    required this.password,
  });
}

// States

sealed class SignUpState {
  const SignUpState();
}

final class SignUpInitial extends SignUpState {
  const SignUpInitial();
}

final class SignUpLoading extends SignUpState {
  const SignUpLoading();
}

final class SignUpSuccess extends SignUpState {
  const SignUpSuccess();
}

final class SignUpFailure extends SignUpState {
  final String message;

  const SignUpFailure(this.message);
}

class SignUpBloc extends Bloc<SignUpEvent, SignUpState> {
  final AuthRepository _authRepository;

  SignUpBloc(this._authRepository) : super(const SignUpInitial()) {
    on<SignUpSubmitted>(_onSubmitted);
  }

  Future<void> _onSubmitted(
    SignUpSubmitted event,
    Emitter<SignUpState> emit,
  ) async {
    if (state is SignUpLoading) return;
    emit(const SignUpLoading());
    try {
      await _authRepository.signUp(
        email: event.email,
        password: event.password,
        displayName: event.name.trim(),
      );
      emit(const SignUpSuccess());
    } on AuthException catch (e) {
      emit(SignUpFailure(e.message));
    } catch (_) {
      emit(
        const SignUpFailure('Could not create the account. Please try again.'),
      );
    }
  }
}
