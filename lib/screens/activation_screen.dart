import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/license_provider.dart';
import '../services/license_service.dart';
import '../utils/haptics.dart';
import '../ui/neu.dart';
import '../widgets/app_snackbars.dart';

/// Tela de ativação — aparece quando o trial expirou ou não foi iniciado.
///
/// - Inicia o teste grátis de 3 horas;
/// - Mostra o ID do aparelho + WhatsApp do suporte (captura de lead);
/// - Entrada de código de ativação;
/// - Painel admin oculto: 7 toques no título + PIN.
class ActivationScreen extends StatelessWidget {
  const ActivationScreen({super.key});

  Future<void> _openWhatsApp(BuildContext context, String message) async {
    final uri = Uri.parse(
        'https://wa.me/$kSupportWhatsApp?text=${Uri.encodeComponent(message)}');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (context.mounted) {
        AppSnack.error(context, 'Não foi possível abrir o WhatsApp.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LicenseProvider>();
    final deviceId = provider.deviceId ?? '…';

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1A0B2E), Color(0xFF121212), Color(0xFF0E1B24)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _AppBadge(),
                  const SizedBox(height: 10),
                  // Título com admin oculto (7 toques)
                  _AdminTrigger(
                    child: const Text(
                      'PEERATTV',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Sua TV sem limites',
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.45),
                        fontSize: 12.5),
                  ),
                  const SizedBox(height: 26),
                  _StatusCard(provider: provider),
                  const SizedBox(height: 14),

                  // ID do aparelho
                  NeuBox(
                    oled: false,
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('SEU ID DE ATIVAÇÃO',
                            style: TextStyle(
                                fontSize: 10,
                                color: Colors.white38,
                                letterSpacing: 1)),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                deviceId,
                                style: const TextStyle(
                                    fontSize: 12.5,
                                    color: Colors.white70,
                                    fontFamily: 'monospace'),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Copiar ID',
                              icon: const Icon(Icons.copy_rounded,
                                  size: 18, color: Colors.tealAccent),
                              onPressed: () {
                                Clipboard.setData(
                                    ClipboardData(text: deviceId));
                                Haptics.medium();
                                AppSnack.info(context, 'ID copiado.');
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // WhatsApp do suporte (lead)
                  SizedBox(
                    width: double.infinity,
                    child: NeuPressable(
                      oled: false,
                      accentBorder: const Color(0xFF25D366),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      onPressed: () {
                        Haptics.medium();
                        _openWhatsApp(
                            context,
                            'Olá! Quero assinar o PeerattV.\n'
                            'Meu ID de ativação: $deviceId');
                      },
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.chat_rounded,
                              color: Color(0xFF25D366), size: 20),
                          SizedBox(width: 10),
                          Text('FALAR COM O SUPORTE NO WHATSAPP',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: Color(0xFF25D366))),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const _CodeEntry(),
                  const SizedBox(height: 18),
                  Text(
                    'Teste grátis de 3 horas • Ativação manual pelo suporte',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 11, color: Colors.white.withOpacity(0.3)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Cartão de status: não iniciado / ativo (contagem) / encerrado
// ---------------------------------------------------------------------------

class _StatusCard extends StatelessWidget {
  final LicenseProvider provider;

  const _StatusCard({required this.provider});

  @override
  Widget build(BuildContext context) {
    if (!provider.trialStarted) {
      return NeuBox(
        oled: false,
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            const Text(
              'Experimente GRÁTIS por 3 horas',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Colors.white),
            ),
            const SizedBox(height: 6),
            Text(
              'Acesso completo a todos os recursos.\nSem cartão, sem compromisso.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 12.5, color: Colors.white.withOpacity(0.5)),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: NeuPressable(
                oled: false,
                accentBorder: NeuTheme.accent2,
                padding: const EdgeInsets.symmetric(vertical: 14),
                onPressed: () async {
                  Haptics.medium();
                  await context.read<LicenseProvider>().startTrial();
                  if (context.mounted) {
                    AppSnack.success(
                        context, 'Teste iniciado! 3 horas de acesso completo.');
                  }
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Icon(Icons.play_circle_fill_rounded,
                        size: 22, color: NeuTheme.accent2),
                    SizedBox(width: 10),
                    Text('INICIAR TESTE GRÁTIS',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: NeuTheme.accent2)),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Trial iniciado: ativo ou encerrado
    final active = provider.status == LicenseStatus.unlocked;
    final remaining = provider.trialRemaining;
    final h = remaining.inHours.toString().padLeft(2, '0');
    final m = remaining.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = remaining.inSeconds.remainder(60).toString().padLeft(2, '0');

    return NeuBox(
      oled: false,
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      border: Border.all(
          color: (active ? Colors.tealAccent : Colors.redAccent)
              .withOpacity(0.4)),
      child: Column(
        children: [
          Icon(
            active ? Icons.hourglass_top_rounded : Icons.timer_off_rounded,
            size: 40,
            color: active ? Colors.tealAccent : Colors.redAccent,
          ),
          const SizedBox(height: 8),
          Text(
            active ? 'TESTE ATIVO' : 'TESTE ENCERRADO',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: active ? Colors.tealAccent : Colors.redAccent,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 8),
          if (active)
            Text(
              '$h:$m:$s',
              style: const TextStyle(
                fontSize: 38,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                fontFamily: 'monospace',
              ),
            )
          else ...[
            const Text(
              'Seu período de teste de 3 horas terminou.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.white70),
            ),
            const SizedBox(height: 4),
            const Text(
              'Assine para continuar assistindo!',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.white),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            active
                ? 'Quando o tempo acabar, o acesso será bloqueado.'
                : 'Fale com o suporte para assinar e receber seu código.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 11, color: Colors.white.withOpacity(0.4)),
          ),
        ],
      ),
    );
  }

  BoxDecoration _cardDecoration({Color? border}) => BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: border?.withOpacity(0.4) ??
                Colors.white.withOpacity(0.1)),
      );
}

// ---------------------------------------------------------------------------
// Entrada de código
// ---------------------------------------------------------------------------

class _CodeEntry extends StatefulWidget {
  const _CodeEntry();

  @override
  State<_CodeEntry> createState() => _CodeEntryState();
}

class _CodeEntryState extends State<_CodeEntry> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('JÁ PAGOU? ATIVE SEU CÓDIGO',
              style: TextStyle(
                  fontSize: 10,
                  color: Colors.white38,
                  letterSpacing: 1)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: NeuField(
                  oled: false,
                  child: TextField(
                    controller: _controller,
                    textCapitalization: TextCapitalization.characters,
                    style: const TextStyle(
                        fontSize: 14,
                        fontFamily: 'monospace',
                        color: Colors.white,
                        letterSpacing: 1.5),
                    decoration: const InputDecoration(
                      hintText: 'XXXX-XXXX-XXXX',
                      isDense: true,
                      border: InputBorder.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              NeuPressable(
                oled: false,
                accentBorder: NeuTheme.accent,
                padding: const EdgeInsets.symmetric(
                    vertical: 12, horizontal: 16),
                onPressed: () async {
                  Haptics.medium();
                  final code = _controller.text.trim();
                  if (code.isEmpty) return;
                  final ok =
                      await context.read<LicenseProvider>().activate(code);
                  if (!context.mounted) return;
                  if (ok) {
                    AppSnack.success(
                        context, 'Ativado com sucesso! Bom filme 🍿');
                  } else {
                    AppSnack.error(context,
                        'Código inválido para este aparelho. Confira com o suporte.');
                  }
                },
                child: const Text('ATIVAR',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: NeuTheme.accent)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Admin oculto (7 toques no título + PIN)
// ---------------------------------------------------------------------------

class _AdminTrigger extends StatefulWidget {
  final Widget child;

  const _AdminTrigger({required this.child});

  @override
  State<_AdminTrigger> createState() => _AdminTriggerState();
}

class _AdminTriggerState extends State<_AdminTrigger> {
  int _taps = 0;
  DateTime? _lastTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        final now = DateTime.now();
        if (_lastTap == null ||
            now.difference(_lastTap!) > const Duration(seconds: 2)) {
          _taps = 0;
        }
        _lastTap = now;
        _taps++;
        Haptics.selection();
        if (_taps >= 7) {
          _taps = 0;
          _askAdminPin(context);
        }
      },
      child: widget.child,
    );
  }

  void _askAdminPin(BuildContext context) {
    final controller = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Painel administrativo'),
        content: TextField(
          controller: controller,
          obscureText: true,
          autofocus: true,
          decoration: const InputDecoration(
              labelText: 'PIN', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              if (controller.text == kAdminPin) {
                Navigator.pop(ctx);
                showModalBottomSheet<void>(
                  context: context,
                  backgroundColor: const Color(0xFF1B1B1F),
                  isScrollControlled: true,
                  shape: const RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(16)),
                  ),
                  builder: (_) => const AdminSheet(),
                );
              } else {
                AppSnack.error(ctx, 'PIN incorreto.');
              }
            },
            child: const Text('Entrar'),
          ),
        ],
      ),
    );
  }
}

class _AppBadge extends StatelessWidget {
  const _AppBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: NeuTheme.surface(false),
        borderRadius: BorderRadius.circular(24),
        boxShadow: NeuTheme.raised(false, distance: 6, blur: 16),
      ),
      child: const EmbossedIcon(
        icon: Icons.live_tv_rounded,
        oled: false,
        size: 38,
      ),
    );
  }
}

class AdminSheet extends StatelessWidget {
  const AdminSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LicenseProvider>();
    final deviceIdCtrl = TextEditingController();
    int selectedDays = 30;
    String? generatedCode;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: StatefulBuilder(
          builder: (context, setState) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Center(
                  child: Text('🛠 Painel administrativo',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Colors.white)),
                ),
                const SizedBox(height: 10),

                // Licença atual
                Text(
                  provider.license != null
                      ? 'Licença: ${provider.license!.days} dia(s) • expira '
                          '${provider.license!.expiresAt().day}/'
                          '${provider.license!.expiresAt().month}'
                      : 'Licença: nenhuma',
                  style: const TextStyle(
                      fontSize: 11.5, color: Colors.white38),
                ),
                const Divider(height: 24, color: Colors.white12),

                // Gerar código
                const Text('Gerar código de ativação',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: Colors.white)),
                const SizedBox(height: 8),
                TextField(
                  controller: deviceIdCtrl,
                  decoration: const InputDecoration(
                    labelText: 'ID do aparelho do cliente',
                    hintText: 'xxxxxxxx-xxxx-…',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final d in const [1, 3, 7, 30, 90, 180, 365])
                      ChoiceChip(
                        label: Text('$d d',
                            style: const TextStyle(fontSize: 11)),
                        selected: selectedDays == d,
                        selectedColor: Colors.deepPurpleAccent,
                        onSelected: (_) =>
                            setState(() => selectedDays = d),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: Colors.deepPurpleAccent,
                      foregroundColor: Colors.white),
                  onPressed: () {
                    final id = deviceIdCtrl.text.trim();
                    if (id.isEmpty) {
                      AppSnack.error(context, 'Cole o ID do cliente.');
                      return;
                    }
                    setState(() {
                      generatedCode =
                          LicenseService.generateCode(id, selectedDays);
                    });
                    Clipboard.setData(ClipboardData(text: generatedCode!));
                    Haptics.success();
                  },
                  icon: const Icon(Icons.vpn_key_rounded, size: 18),
                  label: const Text('Gerar código (copia automático)'),
                ),
                if (generatedCode != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: SelectableText(
                      generatedCode!,
                      style: const TextStyle(
                          fontSize: 18,
                          fontFamily: 'monospace',
                          color: Colors.tealAccent,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                const Divider(height: 24, color: Colors.white12),

                // Leads
                FutureBuilder<List<LeadEntry>>(
                  future: provider.leads(),
                  builder: (context, snap) {
                    final leads = snap.data ?? const <LeadEntry>[];
                    return Row(
                      children: [
                        Text('Leads capturados: ${leads.length}',
                            style: const TextStyle(
                                fontSize: 12.5, color: Colors.white70)),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: leads.isEmpty
                              ? null
                              : () {
                                  final text = leads
                                      .map((l) =>
                                          '${l.deviceId} • visto ${l.lastSeen.day}/${l.lastSeen.month} ${l.lastSeen.hour}h'
                                          '${l.trialStartedAt != null ? ' • teste iniciado' : ''}')
                                      .join('\n');
                                  Clipboard.setData(ClipboardData(text: text));
                                  AppSnack.info(
                                      context, 'Lista de leads copiada.');
                                },
                          icon: const Icon(Icons.copy_all_rounded, size: 16),
                          label: const Text('Copiar',
                              style: TextStyle(fontSize: 11.5)),
                        ),
                      ],
                    );
                  },
                ),
                const Divider(height: 24, color: Colors.white12),

                // Reset
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.redAccent),
                    onPressed: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Zerar teste/licença?'),
                          content: const Text(
                              'Este aparelho voltará para a tela de ativação.'),
                          actions: [
                            TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Cancelar')),
                            FilledButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Zerar')),
                          ],
                        ),
                      );
                      if (confirm == true) {
                        await provider.adminReset();
                        if (context.mounted) Navigator.pop(context);
                      }
                    },
                    icon: const Icon(Icons.restart_alt_rounded, size: 18),
                    label: const Text('Zerar teste deste aparelho'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
