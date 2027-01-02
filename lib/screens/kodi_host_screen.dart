import 'package:flutter/material.dart';

import '../services/kodi/kodi_bridge.dart';
import '../services/kodi/kodi_diagnostics.dart';
import '../services/kodi/kodi_native_diagnostics.dart';
import '../theme/app_theme.dart';
import '../widgets/app_page_route.dart';
import 'kodi_diagnostics_screen.dart';

/// Tela de teste e controle do runtime Kodi isolado.
///
/// A tela não simula reprodução: cada ação chama a ponte real e apresenta o
/// resultado ou o erro devolvido pelo Android/JSON-RPC.
class KodiHostScreen extends StatefulWidget {
  const KodiHostScreen({super.key, this.bridge, this.diagnostics});

  final KodiBridgeContract? bridge;
  final KodiDiagnosticStore? diagnostics;

  @override
  State<KodiHostScreen> createState() => _KodiHostScreenState();
}

class _KodiHostScreenState extends State<KodiHostScreen> {
  late final KodiBridgeContract _bridge;
  late final KodiDiagnosticStore _diagnostics;
  late final bool _ownsBridge;
  late final bool _ownsDiagnostics;
  KodiNativeDiagnostics? _nativeDiagnostics;

  bool _busy = false;
  bool _available = false;
  bool _addonsLoaded = false;
  String _status = 'Toque em Verificar runtime para testar a ponte.';
  String? _error;
  List<KodiAddon> _addons = <KodiAddon>[];

  @override
  void initState() {
    super.initState();
    _ownsBridge = widget.bridge == null;
    _ownsDiagnostics = widget.diagnostics == null;
    _diagnostics = widget.diagnostics ?? KodiDiagnosticStore();
    _bridge = widget.bridge ?? KodiBridge(diagnostics: _diagnostics);
    if (widget.bridge == null) {
      _nativeDiagnostics = KodiNativeDiagnostics(_diagnostics);
      _nativeDiagnostics!.start();
    }
  }

  @override
  void dispose() {
    _nativeDiagnostics?.dispose();
    if (_ownsBridge) _bridge.dispose();
    if (_ownsDiagnostics) _diagnostics.dispose();
    super.dispose();
  }

  Future<void> _run(
    Future<void> Function() action, {
    String operation = 'kodi_action',
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      _diagnostics.recordError(error, operation: operation);
      setState(() => _error = _errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _errorMessage(Object error) {
    if (error is KodiBridgeException) {
      return '${error.code}: ${error.message}';
    }
    if (error is ArgumentError) {
      return error.message?.toString() ?? error.toString();
    }
    return error.toString();
  }

  Future<void> _checkAvailability() => _run(
        () async {
          final available = await _bridge.isAvailable();
          if (!mounted) return;
          _diagnostics.runtimeStatus(available);
          setState(() {
            _available = available;
            _status = available
                ? 'Runtime Kodi respondendo pelo JSON-RPC.'
                : 'Runtime Kodi não respondeu. Abra o Kodi e tente novamente.';
            if (!available) {
              _addons = <KodiAddon>[];
              _addonsLoaded = false;
            }
          });
        },
        operation: 'isAvailable',
      );

  Future<void> _startKodi() => _run(
        () async {
          _diagnostics.runtimeStarted();
          setState(() => _status = 'Solicitando a Activity Kodi...');
          await _bridge.start();
          final available = await _bridge.isAvailable();
          if (!mounted) return;
          _diagnostics.runtimeStatus(available);
          setState(() {
            _available = available;
            _status = available
                ? 'Runtime Kodi respondendo pelo JSON-RPC.'
                : 'Activity solicitada, mas o JSON-RPC ainda não responde. Aguarde e verifique novamente.';
          });
        },
        operation: 'start',
      );

  Future<void> _loadAddons() => _run(
        () async {
          final addons = await _bridge.listVideoAddons();
          if (!mounted) return;
          _diagnostics.recordInfo(
            'listVideoAddons',
            '${addons.length} add-on(s) de vídeo carregado(s).',
          );
          setState(() {
            _addons = addons;
            _addonsLoaded = true;
            _status = addons.isEmpty
                ? 'Nenhum add-on de vídeo instalado e habilitado.'
                : '${addons.length} add-on(s) de vídeo encontrado(s).';
          });
        },
        operation: 'listVideoAddons',
      );

  Future<void> _openAddon(KodiAddon addon) => _run(
        () async {
          await _bridge.openAddon(addon.id);
          if (!mounted) return;
          _diagnostics.recordInfo(
            'openAddon',
            'Comando enviado ao add-on ${addon.id}.',
          );
          setState(() =>
              _status = 'Comando enviado ao Kodi: ${addon.name}.');
        },
        operation: 'openAddon',
      );

  Future<void> _stopPlayback() => _run(
        () async {
          final stopped = await _bridge.stopVideoPlayback();
          if (!mounted) return;
          _diagnostics.recordInfo(
            'stopVideoPlayback',
            stopped
                ? 'Comando de parada enviado ao player de vídeo.'
                : 'Nenhum player de vídeo ativo foi encontrado.',
          );
          setState(() => _status = stopped
              ? 'Comando de parada enviado ao player de vídeo.'
              : 'Nenhum player de vídeo ativo foi encontrado.');
        },
        operation: 'stopVideoPlayback',
      );

  @override
  Widget build(BuildContext context) {
    // O store pode mudar de fora desta tela; a UI deve acompanhar o status.
    return AnimatedBuilder(
      animation: _diagnostics,
      builder: (context, _) => Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Kodi Isolado')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(),
              const SizedBox(height: 16),
              _buildStatus(),
              const SizedBox(height: 12),
              _buildRuntimeInfo(),
              if (_error != null) ...[
                const SizedBox(height: 12),
                _buildError(_error!),
              ],
              const SizedBox(height: 20),
              _buildActions(),
              const SizedBox(height: 24),
              _buildAddons(),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildRuntimeInfo() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Runtime: ${_diagnostics.runtimeStatusLabel}',
            style: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Tempo desde a inicialização: ${_formatDuration(_diagnostics.runtimeUptime)}',
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          if (_diagnostics.lastError != null) ...[
            const SizedBox(height: 6),
            SelectableText(
              'Último erro: ${_diagnostics.lastError}',
              style: const TextStyle(color: Colors.orangeAccent, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  void _openDiagnostics() {
    Navigator.of(context).push(
      AppPageRoute<void>(
        builder: (_) => KodiDiagnosticsScreen(
          store: _diagnostics,
          clearLogs: _nativeDiagnostics?.clear,
        ),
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

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF312E81), Color(0xFF164E63)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white12),
      ),
      child: const Row(
        children: [
          Icon(Icons.tv_rounded, color: AppColors.primaryLight, size: 42),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Kodi no seu PeerattV',
                  style: TextStyle(
                    color: AppColors.text,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Teste a ponte real; o resultado depende do runtime integrado neste APK.',
                  style: TextStyle(color: AppColors.muted, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatus() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _available ? AppColors.accent.withOpacity(0.5) : Colors.white12,
        ),
      ),
      child: Row(
        children: [
          Icon(
            _available ? Icons.check_circle_rounded : Icons.help_outline_rounded,
            color: _available ? AppColors.accent : AppColors.muted,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _status,
              style: const TextStyle(color: AppColors.text, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError(String message) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.orangeAccent.withOpacity(0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.orangeAccent.withOpacity(0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: Colors.orangeAccent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: Colors.orangeAccent, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ElevatedButton.icon(
          onPressed: _busy ? null : _startKodi,
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text(_busy ? 'Processando...' : 'Abrir Kodi'),
          style: _buttonStyle(background: AppColors.primary),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _busy ? null : _checkAvailability,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Verificar runtime'),
          style: _buttonStyle(),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _busy ? null : _loadAddons,
          icon: const Icon(Icons.extension_rounded),
          label: const Text('Listar add-ons instalados'),
          style: _buttonStyle(),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _busy ? null : _stopPlayback,
          icon: const Icon(Icons.stop_rounded),
          label: const Text('Parar player'),
          style: _buttonStyle(),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _openDiagnostics,
          icon: const Icon(Icons.bug_report_outlined),
          label: const Text('Logs e diagnóstico'),
          style: _buttonStyle(),
        ),
      ],
    );
  }

  ButtonStyle _buttonStyle({Color? background}) {
    return ButtonStyle(
      backgroundColor: background == null
          ? null
          : MaterialStateProperty.all(background),
      foregroundColor: MaterialStateProperty.all(AppColors.text),
      side: background == null
          ? const MaterialStatePropertyAll(BorderSide(color: Colors.white24))
          : null,
      padding: const MaterialStatePropertyAll(
        EdgeInsets.symmetric(vertical: 15, horizontal: 18),
      ),
      shape: MaterialStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  Widget _buildAddons() {
    if (!_addonsLoaded) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Add-ons instalados',
          style: TextStyle(
            color: AppColors.text,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        if (_addons.isEmpty)
          const Text(
            'Nenhum add-on de vídeo instalado e habilitado no runtime.',
            style: TextStyle(color: AppColors.muted),
          )
        else
          ..._addons.map(
            (addon) => Card(
              child: ListTile(
                leading: const Icon(Icons.extension_rounded, color: AppColors.accent),
                title: Text(addon.name),
                subtitle: Text('${addon.id}\n${addon.version}'),
                onTap: _busy ? null : () => _openAddon(addon),
                trailing: IconButton(
                  tooltip: 'Abrir add-on no Kodi',
                  onPressed: _busy ? null : () => _openAddon(addon),
                  icon: const Icon(Icons.play_arrow_rounded),
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        const Text(
          'Use somente add-ons e conteúdo que você tenha direito de acessar.',
          style: TextStyle(color: AppColors.muted, fontSize: 12),
        ),
      ],
    );
  }
}
