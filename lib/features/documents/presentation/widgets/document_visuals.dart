import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tones.dart';
import '../../../../core/widgets/category_tag.dart';
import '../../../../core/widgets/tone_icon_tile.dart';
import '../../../categories/data/models/category_item.dart';
import '../../data/models/document_item.dart';

const String kNoCategoryLabel = 'No category';

/// Text colour of an expiry date: red if overdue, amber if expiring soon.
Color expiryColor(ExpiryStatus status) => switch (status) {
  ExpiryStatus.overdue => AppColors.danger,
  ExpiryStatus.upcoming => AppColors.amber,
  ExpiryStatus.none => AppColors.muted,
  ExpiryStatus.valid => AppColors.ink,
};

FontWeight expiryWeight(ExpiryStatus status) =>
    status == ExpiryStatus.overdue || status == ExpiryStatus.upcoming
    ? FontWeight.w700
    : FontWeight.w500;

AppTone toneFor(CategoryItem? category) =>
    category == null ? AppTone.slate : AppTone.fromKey(category.toneKey);

IconData iconFor(CategoryItem? category) => category == null
    ? Icons.folder_outlined
    : AppIcons.categoryIcon(category.iconKey);

/// Document icon tile coloured by its category.
class DocumentIconTile extends StatelessWidget {
  final CategoryItem? category;
  final double size;

  const DocumentIconTile({super.key, required this.category, this.size = 40});

  @override
  Widget build(BuildContext context) {
    return ToneIconTile(
      icon: iconFor(category),
      tone: toneFor(category),
      size: size,
      iconSize: size * 0.48,
    );
  }
}

/// Category tag for a document ("No category" when unassigned).
class DocumentCategoryTag extends StatelessWidget {
  final CategoryItem? category;

  const DocumentCategoryTag({super.key, required this.category});

  @override
  Widget build(BuildContext context) {
    return CategoryTag(
      label: category?.name ?? kNoCategoryLabel,
      tone: toneFor(category),
    );
  }
}

/// Expiry date text coloured by [ExpiryStatus].
class ExpiryText extends StatelessWidget {
  final DocumentItem document;
  final double fontSize;

  const ExpiryText({super.key, required this.document, this.fontSize = 11});

  @override
  Widget build(BuildContext context) {
    final status = document.expiryStatus();
    return Text(
      document.expiryLabel,
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: expiryWeight(status),
        color: expiryColor(status),
      ),
    );
  }
}
