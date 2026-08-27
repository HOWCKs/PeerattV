/// Folha de configurações do app (acessível pelo ⚙ no cabeçalho do menu).
///
/// Pacote A: toggle de haptics. Pacote C adicionará tema OLED, tamanho de
/// fonte e sons de navegação aqui.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/settings_provider.dart';
import '../utils/haptics.dart';

/// Botão ⚙ do cabeçalho — abre a folha de configurações.
class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Configurações',
      icon: const Icon(Icons.settings_outlined, color: Colors.white70),
      onPressed: () {
        Haptics.light();
        showModalBottomSheet<void>(
          context: context,
          backgroundColor: const Color(0xFF1B1B1F),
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
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Configurações',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Colors.white),
              ),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.vibration_rounded,
                  color: Colors.deepPurpleAccent),
              title: const Text('Vibração (feedback tátil)',
                  style: TextStyle(fontSize: 14, color: Colors.white)),
              subtitle: const Text(
                'Resposta tátil ao tocar, trocar canal e favoritar',
                style: TextStyle(fontSize: 11.5, color: Colors.white38),
              ),
              value: settings.hapticsEnabled,
              activeColor: Colors.deepPurpleAccent,
              onChanged: (v) async {
                await context.read<SettingsProvider>().setHapticsEnabled(v);
                if (v) Haptics.success();
              },
            ),
            const Divider(height: 24, color: Colors.white12),
            SwitchListTile(
              secondary: const Icon(Icons.dark_mode_rounded,
                  color: Colors.black87),
              title: const Text('Tema OLED (preto puro)',
                  style: TextStyle(fontSize: 14, color: Colors.white)),
              subtitle: const Text(
                'Economiza bateria em telas AMOLED',
                style: TextStyle(fontSize: 11.5, color: Colors.white38),
              ),
              value: settings.oledEnabled,
              activeColor: Colors.deepPurpleAccent,
              onChanged: (v) {
                Haptics.light();
                context.read<SettingsProvider>().setOledEnabled(v);
              },
            ),
            ListTile(
              leading: const Icon(Icons.text_fields_rounded,
                  color: Colors.lightBlueAccent),
              title: const Text('Tamanho do texto',
                  style: TextStyle(fontSize: 14, color: Colors.white)),
              subtitle: Slider(
                value: settings.fontScale,
                min: 0.85,
                max: 1.3,
                divisions: 3,
                label: _fontLabel(settings.fontScale),
                activeColor: Colors.deepPurpleAccent,
                onChanged: (v) {
                  Haptics.selection();
                  context.read<SettingsProvider>().setFontScale(v);
                },
              ),
              trailing: Text(
                _fontLabel(settings.fontScale),
                style: const TextStyle(
                    fontSize: 11.5, color: Colors.white38),
              ),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.volume_up_rounded,
                  color: Colors.amberAccent),
              title: const Text('Sons de navegação (TV)',
                  style: TextStyle(fontSize: 14, color: Colors.white)),
              subtitle: const Text(
                'Beep sutil ao mover o foco com o controle',
                style: TextStyle(fontSize: 11.5, color: Colors.white38),
              ),
              value: settings.navSounds,
              activeColor: Colors.deepPurpleAccent,
              onChanged: (v) =>
                  context.read<SettingsProvider>().setNavSounds(v),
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
