import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_loading_indicator.dart';
import 'loading_skeleton.dart';

enum LoadingViewVariant { full, inline, skeleton }

/// Shared loading UI for catalogs, lists, grids and the video player.
///
/// The skeleton variant expects a bounded height, normally inside an
/// [Expanded], because it renders a list or grid of placeholder cards.
class LoadingView extends StatelessWidget {
  final String message;
  final LoadingViewVariant variant;
  final bool isGrid;
  final bool showMessage;

  const LoadingView({
    super.key,
    this.message = 'Carregando canais...',
    this.variant = LoadingViewVariant.full,
    this.isGrid = true,
    this.showMessage = true,
  });

  @override
  Widget build(BuildContext context) {
    switch (variant) {
      case LoadingViewVariant.inline:
        return _buildInline();
      case LoadingViewVariant.skeleton:
        return _buildSkeleton();
      case LoadingViewVariant.full:
        return _buildFull(context);
    }
  }

  Widget _buildFull(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLoadingIndicator(size: 52),
            if (showMessage) ...[
              const SizedBox(height: 16),
              Text(
                message,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: AppColors.muted,
                    ),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInline() {
    return Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AppLoadingIndicator(size: 24),
          if (showMessage) ...[
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                message,
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSkeleton() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Row(
            children: [
              const AppLoadingIndicator(size: 26),
              const SizedBox(width: 10),
              if (showMessage)
                Expanded(
                  child: Text(
                    message,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(child: LoadingSkeleton(isGrid: isGrid)),
      ],
    );
  }
}
