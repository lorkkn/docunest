import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/storage/file_storage_repository.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/snackbars.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../auth/bloc/auth_bloc.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../auth/data/user_display.dart';
import '../../bloc/profile_bloc.dart';
import '../../data/user_profile_repository.dart';

/// Profile & Settings section (FR 4.1.4–4.1.7), driven by [ProfileBloc].
class ProfileView extends StatelessWidget {
  const ProfileView({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => ProfileBloc(
        context.read<AuthRepository>(),
        profiles: context.read<UserProfileRepository>(),
        fileStorage: context.read<FileStorageRepository>(),
      ),
      child: const _ProfileContent(),
    );
  }
}

class _ProfileContent extends StatefulWidget {
  const _ProfileContent();

  @override
  State<_ProfileContent> createState() => _ProfileContentState();
}

class _ProfileContentState extends State<_ProfileContent> {
  late final AuthRepository _authRepository;
  final _profileFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  String? _photoUrl;

  final List<String> _predefinedAvatars = const [
    'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=150',
    'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=150',
    'https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=150',
    'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=150',
  ];

  @override
  void initState() {
    super.initState();
    _authRepository = context.read<AuthRepository>();
    final user = _authRepository.currentUser;
    _nameController = TextEditingController(text: user.nameForDisplay);
    _photoUrl = user?.photoURL;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _onSaveProfile() {
    if (!_profileFormKey.currentState!.validate()) return;
    context.read<ProfileBloc>().add(
      ProfileSaveRequested(
        displayName: _nameController.text,
        photoUrl: _photoUrl,
      ),
    );
  }

  static const _maxPhotoBytes = 5 * 1024 * 1024;

  /// FR 4.1.6: picks a JPG/PNG on the device and uploads it to cloud storage.
  Future<void> _uploadPhotoFromDevice() async {
    final bloc = context.read<ProfileBloc>();
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: 'Choose a profile photo',
        type: FileType.custom,
        allowedExtensions: const ['jpg', 'jpeg', 'png'],
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.length > _maxPhotoBytes) {
        showErrorSnackBar(context, 'The photo must be 5 MB or smaller.');
        return;
      }
      final isPng = file.name.toLowerCase().endsWith('.png');
      bloc.add(
        ProfilePhotoUploadRequested(
          bytes: bytes,
          mimeType: isPng ? 'image/png' : 'image/jpeg',
        ),
      );
    } catch (_) {
      if (mounted) showErrorSnackBar(context, 'Could not open the photo.');
    }
  }

  void _onChangePassword() {
    if (!_passwordFormKey.currentState!.validate()) return;
    context.read<ProfileBloc>().add(
      PasswordChangeRequested(_newPasswordController.text),
    );
  }

  void _onProfileState(BuildContext context, ProfileState state) {
    final message = state.message;
    if (message == null) return;
    if (state.photoStatus == OperationStatus.success &&
        state.photoUrl != null &&
        state.photoUrl != _photoUrl) {
      setState(() => _photoUrl = state.photoUrl);
    }
    final failed =
        state.profileStatus == OperationStatus.failure ||
        state.passwordStatus == OperationStatus.failure ||
        state.photoStatus == OperationStatus.failure;
    if (!failed) {
      if (state.passwordStatus == OperationStatus.success) {
        _newPasswordController.clear();
        _confirmPasswordController.clear();
      }
      showSuccessSnackBar(context, message);
      return;
    }
    if (state.requiresRecentLogin) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: AppColors.danger,
            duration: const Duration(seconds: 8),
            action: SnackBarAction(
              label: 'Sign out',
              textColor: Colors.white,
              onPressed: () =>
                  context.read<AuthBloc>().add(const AuthSignOutRequested()),
            ),
          ),
        );
    } else {
      showErrorSnackBar(context, message);
    }
  }

  void _showAvatarDialog() {
    final urlController = TextEditingController(text: _photoUrl ?? '');

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Select Profile Photo'),
              // Fixed width: AlertDialog sizes itself to the content's
              // intrinsic width, and a TextField with a long URL would
              // otherwise stretch the dialog across the whole window.
              content: SizedBox(
                width: 440,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: AppButton(
                          text: 'Upload from device',
                          icon: Icons.upload_outlined,
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            _uploadPhotoFromDevice();
                          },
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'JPG or PNG, up to 5 MB. Saved to cloud storage.',
                        style: TextStyle(fontSize: 11, color: AppColors.muted),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Predefined Avatars:',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: _predefinedAvatars.map((url) {
                          final isSelected = _photoUrl == url;
                          return GestureDetector(
                            onTap: () {
                              setDialogState(() {
                                _photoUrl = url;
                                urlController.text = url;
                              });
                              setState(() {});
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.primary
                                      : Colors.transparent,
                                  width: 3,
                                ),
                              ),
                              child: CircleAvatar(
                                radius: 26,
                                backgroundImage: NetworkImage(url),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Or enter custom HTTPS URL:',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: urlController,
                        decoration: const InputDecoration(
                          hintText: 'https://example.com/avatar.jpg',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (val) {
                          setDialogState(() {
                            _photoUrl = val.trim();
                          });
                          setState(() {});
                        },
                      ),
                      if (_photoUrl != null &&
                          _photoUrl!.startsWith('http')) ...[
                        const SizedBox(height: 12),
                        Center(
                          child: CircleAvatar(
                            radius: 30,
                            backgroundImage: NetworkImage(_photoUrl!),
                            onBackgroundImageError: (_, _) {},
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Done'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = _authRepository.currentUser;
    final email = user.emailForDisplay;
    final initials = initialsFrom(_nameController.text);

    return BlocConsumer<ProfileBloc, ProfileState>(
      listener: _onProfileState,
      builder: (context, state) => Align(
        alignment: Alignment.topCenter,
        child: _buildContent(state, email, initials),
      ),
    );
  }

  Widget _buildContent(ProfileState state, String email, String initials) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 850),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ACCOUNT',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.6,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Profile & Settings',
            style: TextStyle(
              fontSize: 31,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.0,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 28),
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: _showAvatarDialog,
                      child: Container(
                        width: 82,
                        height: 82,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFFD6EADD),
                          image: _photoUrl != null && _photoUrl!.isNotEmpty
                              ? DecorationImage(
                                  image: NetworkImage(_photoUrl!),
                                  fit: BoxFit.cover,
                                )
                              : null,
                        ),
                        alignment: Alignment.center,
                        child: _photoUrl == null || _photoUrl!.isEmpty
                            ? Text(
                                initials,
                                style: const TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary,
                                ),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _nameController.text.isNotEmpty
                                ? _nameController.text
                                : 'User',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            email,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: 10),
                          MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              onTap: _showAvatarDialog,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primarySoft,
                                  border: Border.all(
                                    color: const Color(0xFFB9DDCC),
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  state.photoStatus ==
                                          OperationStatus.inProgress
                                      ? 'Uploading…'
                                      : 'Change Photo',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Divider(),
                ),
                Form(
                  key: _profileFormKey,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isMultiColumn = constraints.maxWidth > 520;
                      if (isMultiColumn) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: AppTextField(
                                label: 'User Name',
                                controller: _nameController,
                                validator: Validators.fullName,
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                            const SizedBox(width: 17),
                            Expanded(
                              child: AppTextField(
                                label: 'Email Address',
                                hintText: email,
                                prefixIcon: Icons.lock_outline,
                                readOnly: true,
                              ),
                            ),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          AppTextField(
                            label: 'User Name',
                            controller: _nameController,
                            validator: Validators.fullName,
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 16),
                          AppTextField(
                            label: 'Email Address',
                            hintText: email,
                            prefixIcon: Icons.lock_outline,
                            readOnly: true,
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 24),
                Align(
                  alignment: Alignment.centerRight,
                  child: SizedBox(
                    width: 140,
                    child: AppButton(
                      text: 'Save Changes',
                      isLoading:
                          state.profileStatus == OperationStatus.inProgress,
                      onPressed: _onSaveProfile,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEEAF8),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.shield_outlined,
                        size: 20,
                        color: Color(0xFF66558E),
                      ),
                    ),
                    const SizedBox(width: 13),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          'Security',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                            color: AppColors.ink,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Update your account password',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Form(
                  key: _passwordFormKey,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final newPassword = AppTextField(
                        label: 'New Password',
                        hintText: 'Enter new password',
                        isPassword: true,
                        controller: _newPasswordController,
                        validator: Validators.newPassword,
                      );
                      final confirmPassword = AppTextField(
                        label: 'Confirm New Password',
                        hintText: 'Repeat new password',
                        isPassword: true,
                        controller: _confirmPasswordController,
                        validator: (value) =>
                            value != _newPasswordController.text
                            ? 'Passwords do not match'
                            : null,
                      );
                      if (constraints.maxWidth > 520) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: newPassword),
                            const SizedBox(width: 17),
                            Expanded(child: confirmPassword),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          newPassword,
                          const SizedBox(height: 16),
                          confirmPassword,
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        Validators.passwordHint,
                        style: TextStyle(fontSize: 11, color: AppColors.muted),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 160,
                      child: AppButton(
                        text: 'Change Password',
                        isLoading:
                            state.passwordStatus == OperationStatus.inProgress,
                        variant: AppButtonVariant.secondary,
                        onPressed: _onChangePassword,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 19),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFAFA),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFECD6D3)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        'Sign out of DocuNest',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'You can securely sign in again at any time.',
                        style: TextStyle(fontSize: 11, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 120,
                  child: AppButton(
                    text: 'Sign Out',
                    variant: AppButtonVariant.text,
                    icon: Icons.logout,
                    onPressed: () => context.read<AuthBloc>().add(
                      const AuthSignOutRequested(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
