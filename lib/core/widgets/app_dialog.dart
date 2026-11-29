import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'app_button.dart';

/// Rounded modal card used for confirmations and small forms
/// (design `.category-modal`).
class AppDialog extends StatelessWidget {
  final IconData icon;
  final bool danger;
  final String title;
  final String message;
  final Widget? content;
  final List<Widget> actions;

  const AppDialog({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.actions,
    this.content,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.surface,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 430),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: danger ? AppColors.dangerSoft : AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  icon,
                  size: 23,
                  color: danger ? AppColors.danger : AppColors.primary,
                ),
              ),
              const SizedBox(height: 15),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                message,
                style: const TextStyle(
                  fontSize: 11,
                  height: 1.6,
                  color: AppColors.muted,
                ),
              ),
              if (content != null) ...[const SizedBox(height: 20), content!],
              const SizedBox(height: 24),
              const Divider(height: 1, color: AppColors.border),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  for (var i = 0; i < actions.length; i++) ...[
                    if (i > 0) const SizedBox(width: 9),
                    actions[i],
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows a "Delete …?" confirmation; resolves to true when confirmed.
Future<bool> showDeleteConfirmation(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AppDialog(
      icon: Icons.delete_outline,
      danger: true,
      title: title,
      message: message,
      actions: [
        AppButton(
          text: 'Cancel',
          variant: AppButtonVariant.secondary,
          fullWidth: false,
          onPressed: () => Navigator.of(dialogContext).pop(false),
        ),
        AppButton(
          text: 'Delete',
          variant: AppButtonVariant.danger,
          fullWidth: false,
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
