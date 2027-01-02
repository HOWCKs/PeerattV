import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Compact static placeholder for images and small inline loading states.
///
/// It intentionally avoids creating an animation controller for every logo
/// rendered in a long channel list or grid.
class LoadingPlaceholder extends StatelessWidget {
  final double size;
  final IconData icon;

  const LoadingPlaceholder({
    super.key,
    this.size = 40,
    this.icon = Icons.tv_outlined,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: Colors.white12),
      ),
      child: Icon(
        icon,
        size: size * 0.48,
        color: AppColors.muted,
      ),
    );
  }
}
