import 'package:flutter/material.dart';

import '../services/kodi/kodi_bridge.dart';
import '../theme/app_theme.dart';

/// Tela de teste e controle do runtime Kodi isolado.
///
/// A tela não simula reprodução: cada ação chama a ponte real e apresenta o
/// resultado ou o erro devolvido pelo Android/JSON-RPC.
class KodiHostScreen extends StatefulWidget {
  const KodiHostScreen({super.key, this.bridge});

  final KodiBridgeContract? bridge;

  @override
  State<KodiHostScreen> createState() => _KodiHostScreenState();
}

class _KodiHostScreenState extends State<KodiHostScreen> {
  late final KodiBridgeContract _bridge;
  late final bool _ownsBridge;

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
    _bridge = widget.bridge ?? KodiBridge();
  }

  @override
  void dispose() {
    if (_ownsBridge) _bridge.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) {
        setState(() => _error = _errorMessage(error));
      }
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

  Future<void> _checkAvailability() => _run(() async {
        final available = await _bridge.isAvailable();
        if (!mounted) return;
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
      });

  Future<void> _startKodi() => _run(() async {
        setState(() => _status = 'Solicitando a Activity Kodi...');
        await _bridge.start();
        final available = await _bridge.isAvailable();
        if (!mounted) return;
        setState(() {
          _available = available;
          _status = available
              ? 'Runtime Kodi respondendo pelo JSON-RPC.'
              : 'Activity solicitada, mas o JSON-RPC ainda não responde. Aguarde e verifique novamente.';
        });
      });

  Future<void> _loadAddons() => _run(() async {
        final addons = await _bridge.listVideoAddons();
        if (!mounted) return;
        setState(() {
          _addons = addons;
          _addonsLoaded = true;
          _status = addons.isEmpty
              ? 'Nenhum add-on de vídeo instalado e habilitado.'
              : '${addons.length} add-on(s) de vídeo encontrado(s).';
        });
      });

  Future<void> _openAddon(KodiAddon addon) => _run(() async {
        await _bridge.openAddon(addon.id);
        if (!mounted) return;
        setState(() =>
            _status = 'Comando enviado ao Kodi: ${addon.name}.');
      });

  Future<void> _stopPlayback() => _run(() async {
        final stopped = await _bridge.stopVideoPlayback();
        if (!mounted) return;
        setState(() => _status = stopped
            ? 'Comando de parada enviado ao player de vídeo.'
            : 'Nenhum player de vídeo ativo foi encontrado.');
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
    );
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
                  'Motor e add-ons instalados no runtime Android isolado.',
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
          onPressed: _busy || !_available ? null : _loadAddons,
          icon: const Icon(Icons.extension_rounded),
          label: const Text('Listar add-ons instalados'),
          style: _buttonStyle(),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _busy || !_available ? null : _stopPlayback,
          icon: const Icon(Icons.stop_rounded),
          label: const Text('Parar player'),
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
