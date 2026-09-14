/// Ícone **linear** com relevo neumórfico: o traço do ícone recebe sombra
/// dupla (clara em cima/esquerda, escura embaixo/direita) simulando o traço
/// esculpido na superfície — estilo "engraved line icon".
library;

import 'package:flutter/material.dart';

import 'neu.dart';

class EngravedIcon extends StatelessWidget {
  /// Ícone **outline/linear** (ex.: Icons.tv_outlined) — traço fino.
  final IconData icon;
  final bool oled;
  final Color color;
  final double size;

  const EngravedIcon({
    super.key,
    required this.icon,
    required this.oled,
    this.color = NeuTheme.accent,
    this.size = 26,
  });

  @override
  Widget build(BuildContext context) {
    // Realce claro deslocado para cima/esquerda + traço principal.
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Sombra clara (realce do relevo)
        Positioned(
          left: -0.8,
          top: -0.8,
          child: Icon(
            icon,
            size: size,
            color: oled
                ? Colors.white.withOpacity(0.10)
                : Colors.white.withOpacity(0.16),
          ),
        ),
        // Sombra escura (profundidade)
        Positioned(
          left: 0.9,
          top: 0.9,
          child: Icon(
            icon,
            size: size,
            color: oled
                ? Colors.black.withOpacity(0.85)
                : Colors.black.withOpacity(0.55),
          ),
        ),
        // Traço principal colorido
        Icon(icon, size: size, color: color),
      ],
    );
  }
}
