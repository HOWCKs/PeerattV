/// Feedback tátil central do app.
///
/// Uso: `Haptics.selection()`, `Haptics.success()`, `Haptics.error()`,
/// `Haptics.medium()`, `Haptics.heavy()`. Respeita o toggle em
/// Configurações ([SettingsProvider] mantém `enabled` sincronizado).
library;

import 'package:flutter/services.dart';

class Haptics {
  Haptics._();

  /// Flag global sincronizada com SettingsProvider.
  static bool enabled = true;

  /// Tick leve — foco/seleção (navegar listas, chips, D-pad).
  static void selection() {
    if (!enabled) return;
    HapticFeedback.selectionClick();
  }

  /// Toque padrão em botões/tiles.
  static void light() {
    if (!enabled) return;
    HapticFeedback.lightImpact();
  }

  /// Confirmação de ação (importar, salvar).
  static void medium() {
    if (!enabled) return;
    HapticFeedback.mediumImpact();
  }

  /// "Salvo" — duplo pulso rápido (favoritar).
  static void success() {
    if (!enabled) return;
    HapticFeedback.lightImpact();
    Future.delayed(const Duration(milliseconds: 70), () {
      HapticFeedback.lightImpact();
    });
  }

  /// Alerta/erro — pulso grave único.
  static void error() {
    if (!enabled) return;
    HapticFeedback.heavyImpact();
  }

  /// Pulo de canal (engrenagem).
  static void channelTick() {
    if (!enabled) return;
    HapticFeedback.selectionClick();
  }
}
