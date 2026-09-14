/// Folha de configurações do app (acessível pelo ⚙ no cabeçalho do menu).
///
/// Pacote A: toggle de haptics. Pacote C adicionará tema OLED, tamanho de
/// fonte e sons de navegação aqui.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/settings_provider.dart';
import '../ui/engraved_icon.dart';
import '../ui/neu.dart';
import '../utils/haptics.dart';

/// Botão ⚙ do cabeçalho — abre a folha de configurações.
class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key});

  @override
  Widget build(BuildContext context) {
    final oled = context.watch<SettingsProvider>().oledEnabled;
    return IconButton(
      tooltip: 'Configurações',
      icon: const Icon(Icons.settings_outlined, color: Colors.white70),
      onPressed: () {
        Haptics.light();
        showModalBottomSheet<void>(
          context: context,
          backgroundColor: NeuTheme.bg(oled),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          builder: (_) => const SettingsSheet(),
        );
      },
    );
  }
}

class SettingsSheet extends StatelessWidget {
  const SettingsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Configurações',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: NeuTheme.textPrimary),
              ),
            ),
            NeuBox(
              oled: settings.oledEnabled,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  EngravedIcon(
                      icon: Icons.vibration_outlined,
                      oled: settings.oledEnabled),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text('Vibração (feedback tátil)',
                            style: TextStyle(
                                fontSize: 14, color: NeuTheme.textPrimary)),
                        SizedBox(height: 2),
                        Text(
                            'Resposta tátil ao tocar, trocar canal e favoritar',
                            style: TextStyle(
                                fontSize: 11.5, color: NeuTheme.textFaint)),
                      ],
                    ),
                  ),
                  NeuToggle(
                    oled: settings.oledEnabled,
                    value: settings.hapticsEnabled,
                    onChanged: (v) async {
                      await context
                          .read<SettingsProvider>()
                          .setHapticsEnabled(v);
                      if (v) Haptics.success();
                    },
                  ),
                ],
              ),
            ),
            const Divider(height: 24, color: Colors.white12),
            NeuBox(
              oled: settings.oledEnabled,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  EngravedIcon(
                      icon: Icons.dark_mode_outlined,
                      oled: settings.oledEnabled,
                      color: NeuTheme.accent2),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text('Tema OLED (preto puro)',
                            style: TextStyle(
                                fontSize: 14, color: NeuTheme.textPrimary)),
                        SizedBox(height: 2),
                        Text('Economiza bateria em telas AMOLED',
                            style: TextStyle(
                                fontSize: 11.5, color: NeuTheme.textFaint)),
                      ],
                    ),
                  ),
                  NeuToggle(
                    oled: settings.oledEnabled,
                    value: settings.oledEnabled,
                    onChanged: (v) {
                      Haptics.light();
                      context.read<SettingsProvider>().setOledEnabled(v);
                    },
                  ),
                ],
              ),
            ),
            NeuBox(
              oled: settings.oledEnabled,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      EngravedIcon(
                          icon: Icons.text_fields_outlined,
                          oled: settings.oledEnabled,
                          color: Colors.lightBlueAccent),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text('Tamanho do texto',
                            style: TextStyle(
                                fontSize: 14, color: NeuTheme.textPrimary)),
                      ),
                      Text(_fontLabel(settings.fontScale),
                          style: const TextStyle(
                              fontSize: 11.5, color: NeuTheme.textFaint)),
                    ],
                  ),
                  NeuProgress(
                    oled: settings.oledEnabled,
                    value: (settings.fontScale - 0.85) / 0.45,
                  ),
                  Slider(
                    value: settings.fontScale,
                    min: 0.85,
                    max: 1.3,
                    divisions: 3,
                    label: _fontLabel(settings.fontScale),
                    activeColor: NeuTheme.accent,
                    onChanged: (v) {
                      Haptics.selection();
                      context.read<SettingsProvider>().setFontScale(v);
                    },
                  ),
                ],
              ),
            ),
            NeuBox(
              oled: settings.oledEnabled,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  EngravedIcon(
                      icon: Icons.volume_up_outlined,
                      oled: settings.oledEnabled,
                      color: Colors.amberAccent),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text('Sons de navegação (TV)',
                            style: TextStyle(
                                fontSize: 14, color: NeuTheme.textPrimary)),
                        SizedBox(height: 2),
                        Text('Beep sutil ao mover o foco com o controle',
                            style: TextStyle(
                                fontSize: 11.5, color: NeuTheme.textFaint)),
                      ],
                    ),
                  ),
                  NeuToggle(
                    oled: settings.oledEnabled,
                    value: settings.navSounds,
                    onChanged: (v) =>
                        context.read<SettingsProvider>().setNavSounds(v),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _fontLabel(double scale) {
  switch (scale) {
    case <= 0.85:
      return 'Pequeno';
    case <= 1.0:
      return 'Normal';
    case <= 1.15:
      return 'Grande';
    default:
      return 'Muito grande';
  }
}
