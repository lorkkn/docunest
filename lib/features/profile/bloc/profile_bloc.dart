import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/storage/file_storage_repository.dart';
import '../../auth/data/auth_repository.dart';
import '../data/user_profile_repository.dart';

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

/// Uploads a new profile photo from the device to cloud storage (FR 4.1.6).
final class ProfilePhotoUploadRequested extends ProfileEvent {
  final Uint8List bytes;
  final String mimeType;

  const ProfilePhotoUploadRequested({
    required this.bytes,
    required this.mimeType,
  });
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
  final OperationStatus photoStatus;

  /// Link to the photo uploaded by the last successful upload.
  final String? photoUrl;

  /// Message for the last finished operation (success or error).
  final String? message;

  /// Firebase asked the user to sign in again before changing the password.
  final bool requiresRecentLogin;

  const ProfileState({
    this.profileStatus = OperationStatus.idle,
    this.passwordStatus = OperationStatus.idle,
    this.photoStatus = OperationStatus.idle,
    this.photoUrl,
    this.message,
    this.requiresRecentLogin = false,
  });

  ProfileState copyWith({
    OperationStatus? profileStatus,
    OperationStatus? passwordStatus,
    OperationStatus? photoStatus,
    String? photoUrl,
    String? message,
    bool requiresRecentLogin = false,
  }) {
    return ProfileState(
      profileStatus: profileStatus ?? this.profileStatus,
      passwordStatus: passwordStatus ?? this.passwordStatus,
      photoStatus: photoStatus ?? this.photoStatus,
      photoUrl: photoUrl ?? this.photoUrl,
      message: message,
      requiresRecentLogin: requiresRecentLogin,
    );
  }
}

class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  final AuthRepository _authRepository;
  final UserProfileRepository _profiles;
  final FileStorageRepository _fileStorage;

  ProfileBloc(
    this._authRepository, {
    required UserProfileRepository profiles,
    required FileStorageRepository fileStorage,
  }) : _profiles = profiles,
       _fileStorage = fileStorage,
       super(const ProfileState()) {
    on<ProfileSaveRequested>(_onSave);
    on<ProfilePhotoUploadRequested>(_onPhotoUpload);
    on<PasswordChangeRequested>(_onPasswordChange);
  }

  /// Mirrors the Firebase Auth profile into Firestore `users/{uid}`.
  Future<void> _syncFirestoreProfile() async {
    final user = _authRepository.currentUser;
    if (user == null) return;
    try {
      await _profiles.saveProfile(profileFromUser(user));
    } catch (_) {
      // Firebase Auth already has the change; Firestore syncs next time.
    }
  }

  Future<void> _onPhotoUpload(
    ProfilePhotoUploadRequested event,
    Emitter<ProfileState> emit,
  ) async {
    if (state.photoStatus == OperationStatus.inProgress) return;
    emit(state.copyWith(photoStatus: OperationStatus.inProgress));
    try {
      final stored = await _fileStorage.uploadAvatar(
        bytes: event.bytes,
        mimeType: event.mimeType,
      );
      await _authRepository.updateProfile(photoURL: stored.url);
      await _syncFirestoreProfile();
      emit(
        state.copyWith(
          photoStatus: OperationStatus.success,
          photoUrl: stored.url,
          message: 'Profile photo updated!',
        ),
      );
    } on FileStorageException catch (e) {
      emit(
        state.copyWith(
          photoStatus: OperationStatus.failure,
          message: e.message,
        ),
      );
    } on AuthException catch (e) {
      emit(
        state.copyWith(
          photoStatus: OperationStatus.failure,
          message: e.message,
        ),
      );
    }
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
      await _syncFirestoreProfile();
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
