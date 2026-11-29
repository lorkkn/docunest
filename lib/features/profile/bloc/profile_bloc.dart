import 'package:flutter_bloc/flutter_bloc.dart';

import '../../auth/data/auth_repository.dart';

// Events

sealed class ProfileEvent {
  const ProfileEvent();
}

/// Saves the display name and the photo URL (FR 4.1.5, 4.1.6).
final class ProfileSaveRequested extends ProfileEvent {
  final String displayName;
  final String? photoUrl;

  const ProfileSaveRequested({required this.displayName, this.photoUrl});
}

/// Changes the password (FR 4.1.7).
final class PasswordChangeRequested extends ProfileEvent {
  final String newPassword;

  const PasswordChangeRequested(this.newPassword);
}

// State

enum OperationStatus { idle, inProgress, success, failure }

class ProfileState {
  final OperationStatus profileStatus;
  final OperationStatus passwordStatus;

  /// Message for the last finished operation (success or error).
  final String? message;

  /// Firebase asked the user to sign in again before changing the password.
  final bool requiresRecentLogin;

  const ProfileState({
    this.profileStatus = OperationStatus.idle,
    this.passwordStatus = OperationStatus.idle,
    this.message,
    this.requiresRecentLogin = false,
  });

  ProfileState copyWith({
    OperationStatus? profileStatus,
    OperationStatus? passwordStatus,
    String? message,
    bool requiresRecentLogin = false,
  }) {
    return ProfileState(
      profileStatus: profileStatus ?? this.profileStatus,
      passwordStatus: passwordStatus ?? this.passwordStatus,
      message: message,
      requiresRecentLogin: requiresRecentLogin,
    );
  }
}

class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  final AuthRepository _authRepository;

  ProfileBloc(this._authRepository) : super(const ProfileState()) {
    on<ProfileSaveRequested>(_onSave);
    on<PasswordChangeRequested>(_onPasswordChange);
  }

  Future<void> _onSave(
    ProfileSaveRequested event,
    Emitter<ProfileState> emit,
  ) async {
    if (state.profileStatus == OperationStatus.inProgress) return;
    emit(state.copyWith(profileStatus: OperationStatus.inProgress));
    try {
      await _authRepository.updateProfile(
        displayName: event.displayName.trim(),
        photoURL: event.photoUrl,
      );
      emit(
        state.copyWith(
          profileStatus: OperationStatus.success,
          message: 'Profile updated successfully!',
        ),
      );
    } on AuthException catch (e) {
      emit(
        state.copyWith(
          profileStatus: OperationStatus.failure,
          message: e.message,
        ),
      );
    }
  }

  Future<void> _onPasswordChange(
    PasswordChangeRequested event,
    Emitter<ProfileState> emit,
  ) async {
    if (state.passwordStatus == OperationStatus.inProgress) return;
    emit(state.copyWith(passwordStatus: OperationStatus.inProgress));
    try {
      await _authRepository.updatePassword(event.newPassword);
      emit(
        state.copyWith(
          passwordStatus: OperationStatus.success,
          message: 'Password changed successfully!',
        ),
      );
    } on AuthException catch (e) {
      emit(
        state.copyWith(
          passwordStatus: OperationStatus.failure,
          message: e.message,
          requiresRecentLogin: e.requiresRecentLogin,
        ),
      );
    }
  }
}
