import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/auth_repository.dart';

// Events

sealed class PasswordResetEvent {
  const PasswordResetEvent();
}

final class PasswordResetSubmitted extends PasswordResetEvent {
  final String email;

  const PasswordResetSubmitted(this.email);
}

// States

sealed class PasswordResetState {
  const PasswordResetState();
}

final class PasswordResetInitial extends PasswordResetState {
  const PasswordResetInitial();
}

final class PasswordResetLoading extends PasswordResetState {
  const PasswordResetLoading();
}

/// The reset email was sent to [email].
final class PasswordResetSent extends PasswordResetState {
  final String email;

  const PasswordResetSent(this.email);
}

final class PasswordResetFailure extends PasswordResetState {
  final String message;

  const PasswordResetFailure(this.message);
}

class PasswordResetBloc extends Bloc<PasswordResetEvent, PasswordResetState> {
  final AuthRepository _authRepository;

  PasswordResetBloc(this._authRepository)
    : super(const PasswordResetInitial()) {
    on<PasswordResetSubmitted>(_onSubmitted);
  }

  Future<void> _onSubmitted(
    PasswordResetSubmitted event,
    Emitter<PasswordResetState> emit,
  ) async {
    if (state is PasswordResetLoading) return;
    emit(const PasswordResetLoading());
    try {
      await _authRepository.sendPasswordResetEmail(event.email);
      emit(PasswordResetSent(event.email.trim()));
    } on AuthException catch (e) {
      emit(PasswordResetFailure(e.message));
    } catch (_) {
      emit(const PasswordResetFailure('Could not send the reset link.'));
    }
  }
}
