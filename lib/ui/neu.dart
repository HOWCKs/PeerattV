/// Sistema de design **Neumorphic** do PeerattV (dark neumorphism adaptado
/// à identidade roxo/teal do app).
///
/// Princípios:
/// - Superfície **sempre igual ao fundo** — a profundidade vem de sombras
///   duplas (escura embaixo/direita, clara em cima/esquerda);
/// - **Convexo** (em relevo): sombras externas + gradiente suave;
/// - **Côncavo** (pressionado/poço): gradiente invertido, sem sombras;
/// - Suporte a **OLED**: superfícies quase pretas com sombras mais discretas.
library;

import 'package:flutter/material.dart';

/// Cores e sombras base.
class NeuTheme {
  NeuTheme._();

  static Color bg(bool oled) =>
      oled ? const Color(0xFF0B0B0F) : const Color(0xFF22232B);

  static Color surface(bool oled) => bg(oled);

  static Color darkShadow(bool oled) => oled
      ? Colors.black.withOpacity(0.9)
      : const Color(0xFF0C0D12);

  static Color lightShadow(bool oled) => oled
      ? Colors.white.withOpacity(0.07)
      : Colors.white.withOpacity(0.075);

  /// Sombras de elemento em relevo (convexo).
  static List<BoxShadow> raised(bool oled,
      {double distance = 5, double blur = 12}) {
    return [
      BoxShadow(
        color: darkShadow(oled),
        offset: Offset(distance, distance),
        blurRadius: blur,
      ),
      BoxShadow(
        color: lightShadow(oled),
        offset: Offset(-distance, -distance),
        blurRadius: blur,
      ),
    ];
  }

  /// Sombras discretas (elementos pequenos).
  static List<BoxShadow> flat(bool oled) => raised(oled, distance: 2, blur: 5);

  /// Gradiente convexo (relevo sutil de luz).
  static Gradient raisedGradient(bool oled) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: oled
            ? const [Color(0xFF15151C), Color(0xFF07070A)]
            : const [Color(0xFF282932), Color(0xFF1C1D24)],
      );

  /// Gradiente côncavo (poço — luz invertida).
  static Gradient pressedGradient(bool oled) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: oled
            ? const [Color(0xFF050508), Color(0xFF16161D)]
            : const [Color(0xFF191A21), const Color(0xFF2B2C35)],
      );

  // ---- Identidade ----------------------------------------------------------
  static const Color accent = Color(0xFF7C4DFF); // roxo
  static const Color accent2 = Color(0xFF00E5CC); // teal
  static const Color danger = Color(0xFFFF5370);
  static const Color textPrimary = Color(0xFFF2F2F6);
  static const Color textSecondary = Colors.white70;
  static const Color textFaint = Colors.white38;
}

/// Cartão/bloco em relevo (convexo).
class NeuBox extends StatelessWidget {
  final Widget child;
  final bool oled;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Gradient? gradient;
  final Border? border;
  final double distance;
  final double? width;

  const NeuBox({
    super.key,
    required this.child,
    required this.oled,
    this.borderRadius = const BorderRadius.all(Radius.circular(18)),
    this.padding = const EdgeInsets.all(14),
    this.margin,
    this.gradient,
    this.border,
    this.distance = 5,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      margin: margin,
      decoration: BoxDecoration(
        color: NeuTheme.surface(oled),
        borderRadius: borderRadius,
        gradient: gradient,
        border: border,
        boxShadow: NeuTheme.raised(oled, distance: distance),
      ),
      padding: padding,
      child: child,
    );
  }
}

/// Botão neumórfico: convexo em repouso, côncavo quando pressionado.
class NeuPressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool oled;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry padding;
  final bool enabled;
  final Color? accentBorder;

  const NeuPressable({
    super.key,
    required this.child,
    required this.oled,
    this.onTap,
    this.borderRadius = const BorderRadius.all(Radius.circular(16)),
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    this.enabled = true,
    this.accentBorder,
  });

  @override
  State<NeuPressable> createState() => _NeuPressableState();
}

class _NeuPressableState extends State<NeuPressable> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final oled = widget.oled;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.enabled ? (_) => setState(() => _pressed = true) : null,
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: widget.enabled
          ? () {
              widget.onTap?.call();
            }
          : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: NeuTheme.surface(oled),
          borderRadius: widget.borderRadius,
          gradient: _pressed ? NeuTheme.pressedGradient(oled) : null,
          border: widget.accentBorder != null
              ? Border.all(color: widget.accentBorder!, width: 1.2)
              : Border.all(color: Colors.white.withOpacity(0.04)),
          boxShadow: _pressed || !widget.enabled
              ? null
              : NeuTheme.raised(oled, distance: 4, blur: 9),
        ),
        padding: widget.padding,
        child: _pressed
            ? Container(
                decoration: BoxDecoration(
                  borderRadius: widget.borderRadius,
                  border: Border.all(
                    color: Colors.white.withOpacity(0.03),
                  ),
                ),
                child: widget.child,
              )
            : widget.child,
      ),
    );
  }
}

/// Campo de entrada côncavo (aparência física de poço).
class NeuField extends StatelessWidget {
  final bool oled;
  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry padding;

  const NeuField({
    super.key,
    required this.oled,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(14)),
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: NeuTheme.pressedGradient(oled),
        border: Border.all(color: Colors.black.withOpacity(0.35)),
      ),
      padding: padding,
      child: child,
    );
  }
}

/// Ícone em relevo (dupla sombra: clara cima/esquerda, escura baixo/direita).
class EmbossedIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final bool oled;

  const EmbossedIcon({
    super.key,
    required this.icon,
    required this.oled,
    this.color = NeuTheme.accent,
    this.size = 26,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size + 22,
      height: size + 22,
      decoration: BoxDecoration(
        color: NeuTheme.surface(oled),
        shape: BoxShape.circle,
        gradient: NeuTheme.raisedGradient(oled),
        boxShadow: NeuTheme.flat(oled),
      ),
      child: Center(
        child: ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              color.withOpacity(0.75),
              color,
              color.withOpacity(0.8),
            ],
          ).createShader(bounds),
          child: Icon(icon, size: size, color: Colors.white),
        ),
      ),
    );
  }
}

/// Barra de progresso tátil (trilho côncavo + preenchimento em gradiente).
class NeuProgress extends StatelessWidget {
  final bool oled;
  final double value; // 0..1
  final double height;
  final Gradient fillGradient;

  const NeuProgress({
    super.key,
    required this.oled,
    required this.value,
    this.height = 8,
    this.fillGradient = const LinearGradient(
        colors: [NeuTheme.accent, NeuTheme.accent2]),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height),
        gradient: NeuTheme.pressedGradient(oled),
        border: Border.all(color: Colors.black.withOpacity(0.3)),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: value.clamp(0.0, 1.0),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(height),
              gradient: fillGradient,
            ),
          ),
        ),
      ),
    );
  }
}

/// Interruptor tátil (trilho côncavo + knob convexo).
class NeuToggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool oled;

  const NeuToggle({
    super.key,
    required this.value,
    required this.onChanged,
    required this.oled,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        width: 58,
        height: 30,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: value
              ? NeuTheme.pressedGradient(oled)
              : NeuTheme.raisedGradient(oled),
          border: Border.all(
            color: value
                ? NeuTheme.accent.withOpacity(0.55)
                : Colors.black.withOpacity(0.3),
          ),
          boxShadow: value
              ? null
              : [
                  BoxShadow(
                    color: NeuTheme.darkShadow(oled),
                    offset: const Offset(2, 2),
                    blurRadius: 4,
                  ),
                ],
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 160),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 24,
            height: 24,
            margin: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: NeuTheme.surface(oled),
              gradient: NeuTheme.raisedGradient(oled),
              boxShadow: [
                BoxShadow(
                  color: NeuTheme.darkShadow(oled),
                  offset: const Offset(1.5, 1.5),
                  blurRadius: 4,
                ),
                BoxShadow(
                  color: NeuTheme.lightShadow(oled),
                  offset: const Offset(-1.5, -1.5),
                  blurRadius: 4,
                ),
              ],
            ),
            child: value
                ? const Center(
                    child: Icon(Icons.check_rounded,
                        size: 15, color: NeuTheme.accent2))
                : const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}
