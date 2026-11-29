import 'package:flutter/material.dart';

import '../theme/app_tones.dart';

/// Rounded square (or circle) with a tinted icon — design `.doc-icon` / `.icon-tile`.
class ToneIconTile extends StatelessWidget {
  final IconData icon;
  final AppTone tone;
  final double size;
  final double iconSize;
  final bool circle;

  const ToneIconTile({
    super.key,
    required this.icon,
    required this.tone,
    this.size = 40,
    this.iconSize = 19,
    this.circle = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tone.background,
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(size * 0.28),
      ),
      child: Icon(icon, size: iconSize, color: tone.foreground),
    );
  }
}
