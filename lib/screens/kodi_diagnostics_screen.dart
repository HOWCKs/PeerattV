import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../services/kodi/kodi_diagnostics.dart';

typedef KodiLogShare = Future<void> Function(String text);
typedef KodiLogClear = Future<void> Function();

/// Tela de diagnóstico com os eventos capturados pela ponte Kodi.
class KodiDiagnosticsScreen extends StatefulWidget {
  const KodiDiagnosticsScreen({
    super.key,
    required this.store,
    this.shareLogs,
    this.clearLogs,
  });

  final KodiDiagnosticStore store;
  final KodiLogShare? shareLogs;
  final KodiLogClear? clearLogs;

  @override
  State<KodiDiagnosticsScreen> createState() => _KodiDiagnosticsScreenState();
}

class _KodiDiagnosticsScreenState extends State<KodiDiagnosticsScreen> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _copyLogs() async {
    await Clipboard.setData(ClipboardData(text: widget.store.toExportText()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Logs de diagnóstico copiados.')),
    );
  }

  Future<void> _clearLogs() async {
    try {
      final clear = widget.clearLogs;
      if (clear != null) {
        await clear();
      } else {
        try {
          await const MethodChannel('com.howcks.peerattv/kodi')
              .invokeMethod<bool>('clearDiagnostics');
        } on MissingPluginException {
          // Non-Android builds still clear the in-memory events.
        }
        widget.store.clear();
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível limpar os logs: $error')),
      );
    }
  }

  Future<void> _shareLogs() async {
    try {
      final text = widget.store.toExportText();
      final share = widget.shareLogs;
      if (share != null) {
        await share(text);
      } else {
        // share_plus 10.x, usado com o Flutter 3.24, expõe esta API estática.
        await Share.share(
          text,
          subject: 'Diagnóstico do Kodi — BurnTV',
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível compartilhar: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Diagnóstico Kodi'),
        actions: [
          IconButton(
            tooltip: 'Limpar eventos',
            onPressed: _clearLogs,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: widget.store,
        builder: (context, _) {
          final store = widget.store;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Runtime: ${store.runtimeStatusLabel}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Tempo desde a inicialização: '
                        '${_formatDuration(store.runtimeUptime)}',
                      ),
                      const SizedBox(height: 8),
                      SelectableText(
                        'Último erro: ${store.lastError ?? 'Nenhum erro registrado.'}',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  ElevatedButton.icon(
                    onPressed: _shareLogs,
                    icon: const Icon(Icons.share_outlined),
                    label: const Text('Compartilhar logs'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _copyLogs,
                    icon: const Icon(Icons.content_copy_outlined),
                    label: const Text('Copiar/exportar'),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                'Eventos (${store.entries.length})',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              if (store.entries.isEmpty)
                const Text('Nenhum evento registrado ainda.')
              else
                ...store.entries.reversed.map(
                  (entry) => Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: SelectableText(entry.toText()),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  static String _formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }
}
