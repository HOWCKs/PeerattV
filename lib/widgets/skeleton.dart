/// Skeletons animados (shimmer) para estados de carregamento.
///
/// Sem dependências externas: AnimationController próprio com gradiente
/// deslizante. Formas espelham o conteúdo real (tiles do menu, cards de
/// canal) para o usuário "ver" o que está chegando.
library;

import 'package:flutter/material.dart';

/// Caixa base com shimmer deslizante.
class ShimmerBox extends StatefulWidget {
  final double? width;
  final double height;
  final BorderRadius borderRadius;

  const ShimmerBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
  });

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: widget.borderRadius,
            gradient: LinearGradient(
              begin: Alignment(-1 - 2 * t, 0),
              end: Alignment(1 + 2 * t, 0),
              colors: const [
                Color(0xFF1E1E1E),
                Color(0xFF2C2C2C),
                Color(0xFF1E1E1E),
              ],
              stops: const [0.35, 0.5, 0.65],
            ),
          ),
        );
      },
    );
  }
}

/// Skeleton do grid de tiles do menu principal.
class SkeletonMenuGrid extends StatelessWidget {
  const SkeletonMenuGrid({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final crossAxisCount = width < 560 ? 2 : (width < 960 ? 3 : 4);
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: GridView.count(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              crossAxisCount: crossAxisCount,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: width < 560 ? 1.45 : 1.75,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (var i = 0; i < crossAxisCount * 2; i++)
                  const ShimmerBox(
                    height: double.infinity,
                    borderRadius: BorderRadius.all(Radius.circular(18)),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Skeleton de card de canal (lista e grade).
class SkeletonChannelCard extends StatelessWidget {
  final bool grid;

  const SkeletonChannelCard({super.key, this.grid = false});

  @override
  Widget build(BuildContext context) {
    if (grid) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ShimmerBox(width: 56, height: 56, borderRadius: BorderRadius.all(Radius.circular(28))),
              SizedBox(height: 10),
              ShimmerBox(width: 90, height: 10),
              SizedBox(height: 6),
              ShimmerBox(width: 60, height: 8),
            ],
          ),
        ),
      );
    }
    return const Card(
      child: ListTile(
        leading: ShimmerBox(width: 44, height: 44, borderRadius: BorderRadius.all(Radius.circular(22))),
        title: ShimmerBox(width: 140, height: 11),
        subtitle: Padding(
          padding: EdgeInsets.only(top: 6),
          child: ShimmerBox(width: 90, height: 9),
        ),
      ),
    );
  }
}

/// Lista de cards de canal em carregamento.
class SkeletonChannelList extends StatelessWidget {
  final int count;
  final bool grid;

  const SkeletonChannelList({super.key, this.count = 8, this.grid = false});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: count,
      itemBuilder: (context, _) => const Padding(
        padding: EdgeInsets.only(bottom: 8),
        child: SkeletonChannelCard(),
      ),
    );
  }
}
