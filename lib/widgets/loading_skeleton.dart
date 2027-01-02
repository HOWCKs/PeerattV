import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A lightweight, pulsing skeleton for channel lists and grids.
///
/// The skeleton expects a bounded height, normally inside an [Expanded].
class LoadingSkeleton extends StatefulWidget {
  final bool isGrid;
  final int itemCount;
  final int? crossAxisCount;

  const LoadingSkeleton({
    super.key,
    this.isGrid = true,
    this.itemCount = 6,
    this.crossAxisCount,
  });

  @override
  State<LoadingSkeleton> createState() => _LoadingSkeletonState();
}

class _LoadingSkeletonState extends State<LoadingSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _opacity = Tween<double>(begin: 0.35, end: 0.8).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    _controller.repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _opacity,
      builder: (context, _) {
        final opacity = _opacity.value;
        return LayoutBuilder(
          builder: (context, constraints) {
            if (!widget.isGrid) {
              return ListView.separated(
                padding: const EdgeInsets.all(16),
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: widget.itemCount,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) =>
                    _SkeletonRow(opacity: opacity),
              );
            }

            final crossAxisCount = widget.crossAxisCount ??
                (constraints.maxWidth >= 1100
                    ? 4
                    : constraints.maxWidth >= 700
                        ? 3
                        : constraints.maxWidth >= 450
                            ? 2
                            : 1);
            return GridView.builder(
              padding: const EdgeInsets.all(16),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                childAspectRatio: 0.86,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: widget.itemCount,
              itemBuilder: (context, index) =>
                  _SkeletonCard(opacity: opacity),
            );
          },
        );
      },
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  final double opacity;

  const _SkeletonCard({required this.opacity});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface.withOpacity(opacity * 0.7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _SkeletonBlock(
                width: 52,
                height: 52,
                opacity: opacity,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SkeletonBlock(
                      width: double.infinity,
                      height: 12,
                      opacity: opacity,
                    ),
                    const SizedBox(height: 8),
                    _SkeletonBlock(
                      width: 80,
                      height: 9,
                      opacity: opacity,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Spacer(),
          _SkeletonBlock(
            width: double.infinity,
            height: 10,
            opacity: opacity,
          ),
        ],
      ),
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  final double opacity;

  const _SkeletonRow({required this.opacity});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 76,
      child: Row(
        children: [
          _SkeletonBlock(
            width: 52,
            height: 52,
            opacity: opacity,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SkeletonBlock(
                  width: double.infinity,
                  height: 12,
                  opacity: opacity,
                ),
                const SizedBox(height: 8),
                _SkeletonBlock(
                  width: 120,
                  height: 9,
                  opacity: opacity,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SkeletonBlock extends StatelessWidget {
  final double width;
  final double height;
  final double opacity;

  const _SkeletonBlock({
    required this.width,
    required this.height,
    required this.opacity,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated.withOpacity(opacity),
        borderRadius: BorderRadius.circular(6),
      ),
    );
  }
}
