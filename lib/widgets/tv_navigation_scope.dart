import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Mantém a navegação por D-pad dentro de um escopo de foco.
///
/// As setas continuam sendo tratadas pelo sistema de foco do Flutter; o Escape
/// (mapa comum do botão Back de controles de TV) volta a rota quando possível.
class TvNavigationScope extends StatelessWidget {
  const TvNavigationScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(
      child: Focus(
        skipTraversal: true,
        // A rota precisa receber Escape mesmo quando nenhum filho tem foco.
        autofocus: true,
        onKeyEvent: (node, event) => _handleKey(context, event),
        child: child,
      ),
    );
  }

  KeyEventResult _handleKey(BuildContext context, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      final navigator = Navigator.maybeOf(context);
      if (navigator != null && navigator.canPop()) {
        navigator.pop();
        return KeyEventResult.handled;
      }
    }
    // Setas, Enter e espaço são deixados para o Focus system e para os
    // botões/ListTiles focáveis, evitando um tratamento duplicado.
    return KeyEventResult.ignored;
  }
}
