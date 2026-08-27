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
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Mais opções (tema OLED, tamanho de fonte e sons de '
                  'navegação) chegam na próxima atualização.',
                  style: TextStyle(fontSize: 11, color: Colors.white30),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
