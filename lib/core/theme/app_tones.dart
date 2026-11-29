import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Colour pairs used for icon tiles and category tags (design: .blue, .mint …).
enum AppTone {
  blue(AppColors.blue, AppColors.blueSoft),
  mint(AppColors.mint, AppColors.mintSoft),
  amber(AppColors.amber, AppColors.amberSoft),
  purple(AppColors.purple, AppColors.purpleSoft),
  rose(AppColors.rose, AppColors.roseSoft),
  slate(AppColors.slate, AppColors.slateSoft);

  const AppTone(this.foreground, this.background);

  final Color foreground;
  final Color background;

  static AppTone fromKey(String? key) => AppTone.values.firstWhere(
    (tone) => tone.name == key,
    orElse: () => AppTone.slate,
  );
}

/// Icons a category can use. Keys are stored in data, so they must not change.
class AppIcons {
  AppIcons._();

  static const Map<String, IconData> category = {
    'folder': Icons.folder_outlined,
    'id': Icons.badge_outlined,
    'medical': Icons.medical_services_outlined,
    'finance': Icons.account_balance_outlined,
    'education': Icons.school_outlined,
    'profile': Icons.person_outline,
    'shield': Icons.verified_user_outlined,
  };

  /// Default tone for each icon, used when a user creates a category.
  static const Map<String, AppTone> defaultTone = {
    'folder': AppTone.mint,
    'id': AppTone.blue,
    'medical': AppTone.mint,
    'finance': AppTone.amber,
    'education': AppTone.purple,
    'profile': AppTone.rose,
    'shield': AppTone.slate,
  };

  static IconData categoryIcon(String? key) =>
      category[key] ?? Icons.folder_outlined;
}
