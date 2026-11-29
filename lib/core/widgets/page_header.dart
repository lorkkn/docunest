import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Eyebrow + title + optional action, as at the top of every app page.
class PageHeader extends StatelessWidget {
  final String eyebrow;
  final Widget title;
  final Widget? action;

  const PageHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    this.action,
  });

  /// Plain-text title variant.
  PageHeader.text({
    Key? key,
    required String eyebrow,
    required String title,
    Widget? action,
  }) : this(
         key: key,
         eyebrow: eyebrow,
         title: Text(title, style: titleStyle),
         action: action,
       );

  static const titleStyle = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.9,
    color: AppColors.ink,
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 28),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eyebrow.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.6,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 6),
                DefaultTextStyle.merge(style: titleStyle, child: title),
              ],
            ),
          ),
          if (action != null) ...[const SizedBox(width: 12), action!],
        ],
      ),
    );
  }
}

/// White rounded panel with a border — design `.panel`.
class AppPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const AppPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}
