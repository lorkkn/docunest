import 'package:flutter/material.dart';

import '../theme/app_tones.dart';

/// Small tinted label with a category name — design `.category-tag`.
class CategoryTag extends StatelessWidget {
  final String label;
  final AppTone tone;

  const CategoryTag({super.key, required this.label, required this.tone});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: tone.foreground,
        ),
      ),
    );
  }
}
