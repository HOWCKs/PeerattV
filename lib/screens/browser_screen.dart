import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../providers/browser_provider.dart';
import '../providers/settings_provider.dart';
import '../ui/neu.dart';
import '../widgets/app_snackbars.dart';

/// Navegador integrado do PeerattV.
///
/// - barra de endereço com busca (Google/Bing/DuckDuckGo/Startpage);
/// - **modo privado**: não grava histórico/favoritos e apaga os cookies da
///   sessão ao sair (logins não permanecem no aparelho);
/// - histórico com exclusão individual/total, favoritos, atalhos recentes;
/// - modo desktop; vídeos rodam dentro da própria página.
///
/// Implementação: o [WebViewController] é criado UMA vez no initState
/// (padrão canônico do webview_flutter) — criar em callbacks async causava
/// race e tela cinza em alguns aparelhos.
class BrowserScreen extends StatefulWidget {
  final String? initialUrl;

  const BrowserScreen({super.key, this.initialUrl});

  @override
  State<BrowserScreen> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends State<BrowserScreen> {
  WebViewController? _controller;
  bool _showHome = true;
  bool _private = false;
  bool _desktopMode = false;
  bool _canGoBack = false;
  bool _canGoForward = false;
  bool _loading = false;
  int _loadProgress = 0;
  String _currentUrl = '';
  String _currentTitle = '';
  String? _pageError;
  bool _stalled = false;
  Timer? _stallTimer;
  final TextEditingController _urlController = TextEditingController();

  static const _startUrl = 'https://www.google.com';
  static const _desktopUa =
      'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) '
      'Chrome/124.0.0.0 Safari/537.36';
  static const _mobileUa =
      'Mozilla/5.0 (Linux; Android 13; PeerattV) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36';

  @override
  void initState() {
    super.initState();
    _initController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<BrowserProvider>().load();
      final initial = widget.initialUrl;
      if (initial != null && initial.isNotEmpty && mounted) {
        _navigate(initial);
      }
    });
  }

  @override
  void dispose() {
    _stallTimer?.cancel();
    if (_private) {
      WebViewCookieManager().clearCookies();
    }
    _urlController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Controller (criado uma única vez)
  // ---------------------------------------------------------------------------

  Future<void> _initController() async {
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFFFFFFFF))
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (mounted) setState(() => _loadProgress = p);
          },
          onPageStarted: (u) {
            if (!mounted) return;
            _stallTimer?.cancel();
            _stallTimer = Timer(const Duration(seconds: 15), () {
              // Alguns aparelhos não renderizam o WebView (tela branca).
              // Oferecemos abrir fora do app em vez de tela morta.
              if (mounted && _loading && !_private) {
                setState(() => _stalled = true);
              }
            });
            setState(() {
              _loading = true;
              _pageError = null;
              _stalled = false;
              _currentUrl = u;
              _urlController.text = u;
            });
          },
          onPageFinished: (u) async {
            String title = u;
            try {
              final result = await _controller!
                  .runJavaScriptReturningResult('document.title');
              title = result?.toString() ?? u;
              if (title.startsWith('"')) title = title.substring(1);
              if (title.endsWith('"')) {
                title = title.substring(0, title.length - 1);
              }
            } catch (_) {}
            bool back = false, fwd = false;
            try {
              back = await _controller!.canGoBack();
              fwd = await _controller!.canGoForward();
            } catch (_) {}
            if (!mounted) return;
            _stallTimer?.cancel();
            setState(() {
              _loading = false;
              _stalled = false;
              _currentTitle = title.isEmpty ? u : title;
              _canGoBack = back;
              _canGoForward = fwd;
            });
            context
                .read<BrowserProvider>()
                .recordVisit(u, _currentTitle, private: _private);
          },
          onWebResourceError: (error) {
            if (!mounted) return;
            setState(() {
              _pageError =
                  'Não foi possível carregar o site (${error.errorType ?? 'erro'}). '
                  'Verifique a conexão ou tente outro endereço.';
              _loading = false;
            });
          },
        ),
      );

    if (controller.platform is AndroidWebViewController) {
      final android = controller.platform as AndroidWebViewController;
      android.setMediaPlaybackRequiresUserGesture(false);
      // Sites pedem permissões (autoplay, fullscreen etc.) — concede.
      android.setOnPlatformPermissionRequest((request) => request.grant());
    }
    await controller.setUserAgent(_desktopMode ? _desktopUa : _mobileUa);

    if (!mounted) return;
    setState(() {
      _controller = controller;
      _loading = true;
    });
    await controller.loadRequest(Uri.parse(_startUrl));
  }

  // ---------------------------------------------------------------------------
  // Navegação
  // ---------------------------------------------------------------------------

  void _navigate(String input) {
    final provider = context.read<BrowserProvider>();
    final target = BrowserProvider.resolveInput(input, provider.engine);
    if (target.isEmpty) return;
    if (_controller == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _showHome = false;
      _loading = true;
      _currentUrl = target;
      _urlController.text = target;
      _pageError = null;
    });
    _controller!
        .loadRequest(Uri.parse(target))
        .catchError((e) {
      if (mounted) {
        setState(() {
          _pageError = 'Falha ao abrir o endereço: $e';
          _loading = false;
        });
      }
    });
  }

  void _goHome() {
    setState(() => _showHome = true);
  }

  void _togglePrivate() {
    setState(() {
      _private = !_private;
    });
    if (_private) {
      _info('Modo privado: histórico e cookies não ficam salvos.');
    } else {
      WebViewCookieManager().clearCookies();
      _info('Sessão privada encerrada: cookies apagados.');
    }
  }

  void _toggleDesktop() {
    setState(() => _desktopMode = !_desktopMode);
    _controller
        ?.setUserAgent(_desktopMode ? _desktopUa : _mobileUa)
        .then((_) => _controller?.reload());
  }

  void _info(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BrowserProvider>();
    final controller = _controller;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: _appBar(provider, controller),
      body: controller == null
          ? const Center(child: CircularProgressIndicator())
          : _showHome
              ? _buildHome(provider)
              : Column(
                  children: [
                    if (_loading && _loadProgress < 100)
                      LinearProgressIndicator(
                        value: _loadProgress / 100,
                        minHeight: 2,
                        backgroundColor: Colors.transparent,
                      ),
                    Expanded(
                      child: _pageError != null
                          ? _errorView()
                          : _stalled
                              ? _stalledView()
                              : Stack(
                                  children: [
                                    _webViewWidget(controller),
                                    if (_loading)
                                      const Positioned(
                                        top: 0,
                                        left: 0,
                                        right: 0,
                                        child: LinearProgressIndicator(
                                            minHeight: 2),
                                      ),
                                  ],
                                ),
                    ),
                    _bottomNav(controller),
                  ],
                ),
    );
  }

  PreferredSizeWidget _appBar(
      BrowserProvider provider, WebViewController? controller) {
    final inPage = controller != null && !_showHome;
    return AppBar(
      toolbarHeight: 60,
      titleSpacing: 8,
      title: Row(
        children: [
          if (!inPage) ...[
            const Icon(Icons.public_rounded, color: Colors.lightBlueAccent),
            const SizedBox(width: 8),
            Text(
              _private ? 'Navegador • privado' : 'Navegador',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
            ),
          ] else ...[
            Expanded(
              child: TextField(
                controller: _urlController,
                style: const TextStyle(fontSize: 13, color: Colors.white),
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: Colors.white.withOpacity(0.06),
                  prefixIcon: Icon(
                    _private ? Icons.lock_rounded : Icons.public_rounded,
                    size: 15,
                    color: _private ? Colors.tealAccent : Colors.white38,
                  ),
                  suffixIcon: _loading
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2)),
                        )
                      : IconButton(
                          icon: const Icon(Icons.refresh, size: 18),
                          onPressed: () => controller?.reload(),
                        ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                ),
                onSubmitted: _navigate,
              ),
            ),
          ],
        ],
      ),
      actions: [
        IconButton(
          tooltip: _private ? 'Sair do modo privado' : 'Modo privado',
          icon: Icon(
            _private ? Icons.lock_rounded : Icons.lock_open_rounded,
            color: _private ? Colors.tealAccent : Colors.white54,
          ),
          onPressed: _togglePrivate,
        ),
        if (inPage)
          PopupMenuButton<String>(
            tooltip: 'Opções',
            color: const Color(0xFF2A2A2A),
            onSelected: (action) {
              switch (action) {
                case 'desktop':
                  _toggleDesktop();
                  break;
                case 'favorite':
                  provider.addFavorite(_currentUrl, _currentTitle);
                  _info('Adicionado aos favoritos.');
                  break;
                case 'history':
                  _openHistorySheet(context);
                  break;
                case 'external':
                  _openExternal();
                  break;
                case 'home':
                  _goHome();
                  break;
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'desktop',
                child: Row(children: [
                  Icon(
                      _desktopMode
                          ? Icons.check_box
                          : Icons.check_box_outline_blank,
                      size: 18,
                      color: Colors.white54),
                  const SizedBox(width: 8),
                  const Text('Modo desktop'),
                ]),
              ),
              const PopupMenuItem(
                value: 'favorite',
                child: Row(children: [
                  Icon(Icons.star_border_rounded, size: 18),
                  SizedBox(width: 8),
                  Text('Favoritar site'),
                ]),
              ),
              const PopupMenuItem(
                value: 'history',
                child: Row(children: [
                  Icon(Icons.history_rounded, size: 18),
                  SizedBox(width: 8),
                  Text('Histórico e favoritos'),
                ]),
              ),
              const PopupMenuItem(
                value: 'external',
                child: Row(children: [
                  Icon(Icons.open_in_new_rounded, size: 18),
                  SizedBox(width: 8),
                  Text('Abrir fora do app'),
                ]),
              ),
              const PopupMenuItem(
                value: 'home',
                child: Row(children: [
                  Icon(Icons.home_rounded, size: 18),
                  SizedBox(width: 8),
                  Text('Página inicial'),
                ]),
              ),
            ],
          ),
      ],
    );
  }

  /// WebView em Hybrid Composition no Android: o modo padrão (TLHC) fica
  /// branco/cinza sem conteúdo em vários aparelhos — forçar HC resolve.
  Widget _webViewWidget(WebViewController controller) {
    if (defaultTargetPlatform == TargetPlatform.android &&
        controller.platform is AndroidWebViewController) {
      return WebViewWidget.fromPlatformCreationParams(
        params: AndroidWebViewWidgetCreationParams(
          controller: controller.platform as AndroidWebViewController,
          displayWithHybridComposition: true,
        ),
      );
    }
    return WebViewWidget(controller: controller);
  }

  // ---------------------------------------------------------------------------
  // Página inicial
  // ---------------------------------------------------------------------------

  Widget _buildHome(BrowserProvider provider) {
    final recents = provider.recentHosts;
    final favs = provider.favorites.take(8).toList();

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: NeuField(
                  oled: context.watch<SettingsProvider>().oledEnabled,
                  borderRadius: BorderRadius.circular(28),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: TextField(
                    style: const TextStyle(color: NeuTheme.textPrimary),
                    decoration: const InputDecoration(
                      hintText: 'Pesquisar ou digitar endereço…',
                      hintStyle: TextStyle(color: NeuTheme.textFaint),
                      prefixIcon:
                          Icon(Icons.search_rounded, size: 20, color: NeuTheme.textFaint),
                      border: InputBorder.none,
                      isDense: true,
                    ),
                    onSubmitted: _navigate,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<SearchEngine>(
                tooltip: 'Motor de busca',
                color: const Color(0xFF2A2A2A),
                onSelected: (e) => provider.setEngine(e),
                icon: const Icon(Icons.search_outlined),
                itemBuilder: (_) => [
                  for (final e in SearchEngine.values)
                    CheckedPopupMenuItem(
                      value: e,
                      checked: provider.engine == e,
                      child: Text(e.label),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Center(
            child: TextButton.icon(
              onPressed: _togglePrivate,
              icon: Icon(
                _private ? Icons.lock_rounded : Icons.lock_open_rounded,
                size: 16,
                color: _private ? Colors.tealAccent : Colors.white38,
              ),
              label: Text(
                _private
                    ? 'Modo privado ativo — nada fica salvo'
                    : 'Ativar modo privado',
                style: TextStyle(
                  fontSize: 11.5,
                  color: _private ? Colors.tealAccent : Colors.white38,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Text('Serviços de streaming',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in _streamingShortcuts) _shortcutChip(s.$1, s.$2, s.$3),
            ],
          ),
          const SizedBox(height: 18),
          if (favs.isNotEmpty) ...[
            Row(
              children: [
                const Icon(Icons.star_rounded,
                    size: 16, color: Colors.amberAccent),
                const SizedBox(width: 6),
                const Text('Favoritos',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const Spacer(),
                TextButton(
                  onPressed: () => _openHistorySheet(context, initialTab: 1),
                  child:
                      const Text('Gerenciar', style: TextStyle(fontSize: 11)),
                ),
              ],
            ),
            ...[
              for (final f in favs)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.star_border_rounded,
                      color: Colors.amberAccent, size: 20),
                  title: Text(f.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13)),
                  subtitle: Text(f.host,
                      style:
                          const TextStyle(fontSize: 10.5, color: Colors.white38)),
                  trailing: IconButton(
                    icon: const Icon(Icons.close,
                        size: 16, color: Colors.white24),
                    onPressed: () => provider.removeFavorite(f.url),
                  ),
                  onTap: () => _navigate(f.url),
                ),
            ],
          ],
          if (recents.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.history_rounded,
                    size: 16, color: Colors.white38),
                const SizedBox(width: 6),
                const Text('Recentes',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const Spacer(),
                TextButton(
                  onPressed: () => provider.clearHistory(),
                  child: const Text('Limpar', style: TextStyle(fontSize: 11)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final r in recents)
                  ActionChip(
                    avatar: const Icon(Icons.public,
                        size: 14, color: Colors.white38),
                    label: Text(r.host, style: const TextStyle(fontSize: 11)),
                    onPressed: () => _navigate(r.url),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  static const List<(String, String, IconData)> _streamingShortcuts = [
    ('Netflix', 'https://www.netflix.com/br/login', Icons.movie_creation_outlined),
    ('Globoplay', 'https://globoplay.globo.com/entrar/', Icons.live_tv_rounded),
    ('YouTube', 'https://www.youtube.com', Icons.ondemand_video_rounded),
    ('Prime Video', 'https://www.primevideo.com', Icons.play_circle_outline_rounded),
    ('Disney+', 'https://www.disneyplus.com/pt-br/login', Icons.auto_awesome_outlined),
    ('Max', 'https://play.max.com', Icons.circle_outlined),
    ('CazéTV', 'https://www.youtube.com/@CazeTVoficial', Icons.sports_soccer_rounded),
  ];

  Widget _shortcutChip(String label, String url, IconData icon) {
    return ActionChip(
      avatar: Icon(icon, size: 16, color: Colors.lightBlueAccent),
      label: Text(label, style: const TextStyle(fontSize: 12)),
      onPressed: () => _navigate(url),
    );
  }

  Future<void> _openExternal() async {
    final uri = Uri.parse(_currentUrl);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      AppSnack.error(context, 'Nenhum navegador externo disponível.');
    }
  }

  /// Fallback quando o WebView não renderiza (tela branca em alguns
  /// aparelhos): oferece abrir no navegador do aparelho.
  Widget _stalledView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.warning_amber_rounded,
                size: 48, color: Colors.amberAccent),
            const SizedBox(height: 14),
            const Text(
              'Este site não carregou no navegador interno',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 15),
            ),
            const SizedBox(height: 6),
            Text(
              'Seu aparelho pode ter o WebView desatualizado. '
              'Abra fora do app para assistir normalmente.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white54, fontSize: 12.5),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.tealAccent,
                foregroundColor: Colors.black,
              ),
              onPressed: _openExternal,
              icon: const Icon(Icons.open_in_new_rounded),
              label: const Text('ABRIR NO NAVEGADOR DO APARELHO'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
              onPressed: () {
                setState(() => _stalled = false);
                _controller?.reload();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Tentar novamente aqui'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded,
                size: 52, color: Colors.white24),
            const SizedBox(height: 12),
            Text(
              _pageError ?? 'Não foi possível carregar a página.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white54, fontSize: 13),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              icon: const Icon(Icons.refresh),
              label: const Text('Recarregar'),
              onPressed: () => _controller?.reload(),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Navegação inferior
  // ---------------------------------------------------------------------------

  Widget _bottomNav(WebViewController controller) {
    final oled = context.watch<SettingsProvider>().oledEnabled;
    return Container(
      decoration: BoxDecoration(
        color: NeuTheme.bg(oled),
        boxShadow: [
          BoxShadow(
            color: NeuTheme.darkShadow(oled),
            offset: const Offset(0, -3),
            blurRadius: 8,
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          IconButton(
            tooltip: 'Voltar',
            icon: Icon(Icons.arrow_back_rounded,
                color: _canGoBack ? Colors.white : Colors.white24),
            onPressed: _canGoBack
                ? () async {
                    if (await controller.canGoBack()) await controller.goBack();
                  }
                : null,
          ),
          IconButton(
            tooltip: 'Avançar',
            icon: Icon(Icons.arrow_forward_rounded,
                color: _canGoForward ? Colors.white : Colors.white24),
            onPressed: _canGoForward
                ? () async {
                    if (await controller.canGoForward()) {
                      await controller.goForward();
                    }
                  }
                : null,
          ),
          IconButton(
            tooltip: 'Favoritar',
            icon: Icon(
              context.watch<BrowserProvider>().isFavorite(_currentUrl)
                  ? Icons.star_rounded
                  : Icons.star_border_rounded,
              color: Colors.amberAccent,
            ),
            onPressed: () {
              context
                  .read<BrowserProvider>()
                  .addFavorite(_currentUrl, _currentTitle);
              _info('Adicionado aos favoritos.');
            },
          ),
          IconButton(
            tooltip: 'Histórico',
            icon:
                const Icon(Icons.history_rounded, color: Colors.white70),
            onPressed: () => _openHistorySheet(context),
          ),
          IconButton(
            tooltip: 'Página inicial',
            icon: const Icon(Icons.home_rounded, color: Colors.white70),
            onPressed: _goHome,
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Sheet: histórico + favoritos
  // ---------------------------------------------------------------------------

  void _openHistorySheet(BuildContext context, {int initialTab = 0}) {
    final provider = context.read<BrowserProvider>();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1B1B1F),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => DefaultTabController(
        length: 2,
        initialIndex: initialTab,
        child: SafeArea(
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.72,
            child: Column(
              children: [
                TabBar(
                  indicatorColor: Colors.lightBlueAccent,
                  tabs: const [
                    Tab(text: 'Histórico'),
                    Tab(text: 'Favoritos'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      AnimatedBuilder(
                        animation: provider,
                        builder: (context, _) => Column(
                          children: [
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              child: Row(
                                children: [
                                  Text('${provider.history.length} visitas',
                                      style: const TextStyle(
                                          fontSize: 11,
                                          color: Colors.white38)),
                                  const Spacer(),
                                  TextButton(
                                    onPressed: () {
                                      provider.clearHistory();
                                      Navigator.pop(ctx);
                                      _info('Histórico apagado.');
                                    },
                                    child: const Text('Apagar tudo',
                                        style: TextStyle(
                                            fontSize: 11.5,
                                            color: Colors.redAccent)),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: provider.history.isEmpty
                                  ? const Center(
                                      child: Text('Sem histórico.',
                                          style: TextStyle(
                                              color: Colors.white38)))
                                  : ListView.builder(
                                      itemCount: provider.history.length,
                                      itemBuilder: (context, index) {
                                        final v = provider.history[index];
                                        return ListTile(
                                          dense: true,
                                          leading: const Icon(
                                              Icons.public_rounded,
                                              size: 18,
                                              color: Colors.white24),
                                          title: Text(v.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                  fontSize: 13)),
                                          subtitle: Text(v.host,
                                              style: const TextStyle(
                                                  fontSize: 10.5,
                                                  color: Colors.white38)),
                                          trailing: IconButton(
                                            icon: const Icon(Icons.close,
                                                size: 15,
                                                color: Colors.white24),
                                            onPressed: () => provider
                                                .removeHistoryEntry(v.url),
                                          ),
                                          onTap: () {
                                            Navigator.pop(ctx);
                                            _navigate(v.url);
                                          },
                                        );
                                      },
                                    ),
                            ),
                          ],
                        ),
                      ),
                      AnimatedBuilder(
                        animation: provider,
                        builder: (context, _) => provider.favorites.isEmpty
                            ? const Center(
                                child: Text('Sem favoritos.',
                                    style:
                                        TextStyle(color: Colors.white38)))
                            : ListView.builder(
                                itemCount: provider.favorites.length,
                                itemBuilder: (context, index) {
                                  final f = provider.favorites[index];
                                  return ListTile(
                                    dense: true,
                                    leading: const Icon(Icons.star_rounded,
                                        size: 18,
                                        color: Colors.amberAccent),
                                    title: Text(f.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 13)),
                                    subtitle: Text(f.url,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontSize: 10.5,
                                            color: Colors.white38)),
                                    trailing: IconButton(
                                      icon: const Icon(Icons.delete_outline,
                                          size: 17, color: Colors.white24),
                                      onPressed: () =>
                                          provider.removeFavorite(f.url),
                                    ),
                                    onTap: () {
                                      Navigator.pop(ctx);
                                      _navigate(f.url);
                                    },
                                  );
                                },
                              ),
                      ),
                    ],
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
