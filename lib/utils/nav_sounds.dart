/// Sons de navegação (estilo TV) para feedback audível no D-pad/controle.
///
/// Usa [SystemSound.type] do sistema (sutil e nativo); sem assets.
library;

import 'package:flutter/services.dart';

class NavSounds {
  NavSounds._();

  static bool enabled = false;

  /// Foco movido (tick de navegação).
  static void tick() {
    if (!enabled) return;
    SystemSound.play(SystemSoundType.alert);
  }

  /// Ação confirmada (dois beeps).
  static void confirm() {
    if (!enabled) return;
    SystemSound.play(SystemSoundType.alert);
    Future.delayed(const Duration(milliseconds: 90), () {
      SystemSound.play(SystemSoundType.alert);
    });
  }
}
