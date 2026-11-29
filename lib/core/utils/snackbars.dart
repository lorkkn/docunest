import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

void showSuccessSnackBar(BuildContext context, String message) =>
    _show(context, message, AppColors.primary);

void showErrorSnackBar(BuildContext context, String message) =>
    _show(context, message, AppColors.danger);

void showInfoSnackBar(BuildContext context, String message) =>
    _show(context, message, AppColors.ink);

void _show(BuildContext context, String message, Color color) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), backgroundColor: color));
}
