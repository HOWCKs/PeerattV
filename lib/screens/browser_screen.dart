import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../providers/browser_provider.dart';

/// Navegador integrado do PeerattV.
///
/// - barra de endereço com busca (Google/Bing/DuckDuckGo/Startpage);
/// - **modo privado**: não grava histórico/favoritos e apaga os cookies da
///   sessão ao fechar (logins não permanecem no aparelho);
/// - histórico com exclusão individual/total, favoritos, atalhos recentes;
/// - modo desktop (ajuda em sites como YouTube/Globoplay);
/// - vídeos rodam dentro da página (gire o aparelho para tela cheia).
class BrowserScreen extends StatefulWidget {
  final String? initialUrl;

  const BrowserScreen({super.key, this.initialUrl});

  @override
  State<BrowserScreen> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends State<BrowserScreen> {
  WebViewController? _controller;
  bool _private = false;
  bool _desktopMode = false;
  bool _canGoBack = false;
  bool _loading = false;
  int _loadProgress = 0;
  String _currentUrl = '';
  String _currentTitle = '';
  final TextEditingController _urlController = TextEditingController();
  final FocusNode _urlFocus = FocusNode();

  static const _desktopUa =
      'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) '
      'Chrome/124.0.0.0 Safari/537.36';
  static const _mobileUa =
      'Mozilla/5.0 (Linux; Android 13; PeerattV) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await context.read<BrowserProvider>().load();
      if (!mounted) return;
      final initial = widget.initialUrl;
      if (initial != null && initial.isNotEmpty) {
        _navigate(initial);
      }
    });
  }

  @override
  void dispose() {
    // Modo privado: apaga cookies da sessão ao sair (contas não persistem).
    if (_private) {
      WebViewCookieManager().clearCookies();
    }
    _urlController.dispose();
    _urlFocus.dispose();
    super.dispose();
  }

  Future<void> _setupController(String url) async {
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) {
          if (mounted) setState(() => _loadProgress = p);
        },
        onPageStarted: (u) {
          if (mounted) {
            setState(() {
              _loading = true;
              _currentUrl = u;
              _urlController.text = u;
            });
          }
        },
        onPageFinished: (u) async {
          if (!mounted) return;
          String title = u;
          try {
            final result = await _controller!
                .runJavaScriptReturningResult('document.title');
            title = result?.toString() ?? u;
            if (title.startsWith('"')) title = title.substring(1);
            if (title.endsWith('"')) title = title.substring(0, title.length - 1);
          } catch (_) {}
          if (mounted) {
            bool canBack = false;
            try {
              canBack = await _controller!.canGoBack();
            } catch (_) {}
            if (mounted) {
              setState(() => _canGoBack = canBack);
            }
          }
          if (mounted) {
            setState(() {
              _loading = false;
              _currentTitle = title.isEmpty ? u : title;
            });
          }
          if (mounted) {
            context
                .read<BrowserProvider>()
                .recordVisit(u, _currentTitle, private: _private);
          }
        },
        onNavigationRequest: (request) => NavigationDecision.navigate,
      ));

    if (controller.platform is AndroidWebViewController) {
      (controller.platform as AndroidWebViewController)
          .setMediaPlaybackRequiresUserGesture(false);
    }
    await controller.setUserAgent(_desktopMode ? _desktopUa : _mobileUa);

    setState(() {
      _controller = controller;
      _currentUrl = url;
      _loading = true;
      _urlController.text = url;
    });
    await controller.loadRequest(Uri.parse(url));
  }

  void _navigate(String url) {
    final target = BrowserProvider.resolveInput(url, context.read<BrowserProvider>().engine);
    if (target.isEmpty) return;
    if (_controller == null) {
      _setupController(target);
    } else {
      setState(() => _currentUrl = target);
      _controller!.loadRequest(Uri.parse(target));
    }
    FocusManager.instance.primaryFocus?.unfocus();
  }

  void _togglePrivate() {
    setState(() {
      _private = !_private;
      if (_private) {
        _info('Modo privado: histórico e cookies não ficam salvos.');
      } else {
        WebViewCookieManager().clearCookies();
        _info('Modo normal: cookies da sessão privada apagados.');
      }
    });
  }

  void _info(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  void _reloadWithUa() {
    final controller = _controller;
    if (controller == null) return;
    controller.setUserAgent(_desktopMode ? _desktopUa : _mobileUa);
    controller.reload();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BrowserProvider>();
    final browser = _controller;

    return Scaffold(
      appBar: browser == null || _isHome
          ? AppBar(
              title: Row(
                children: [
                  const Icon(Icons.public_rounded, color: Colors.lightBlueAccent),
                  const SizedBox(width: 8),
                  Text(
                    _private ? 'Navegador • privado' : 'Navegador',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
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
              ],
            )
          : AppBar(
              toolbarHeight: 60,
              titleSpacing: 0,
              title: TextField(
                controller: _urlController,
                focusNode: _urlFocus,
                style: const TextStyle(fontSize: 13, color: Colors.white),
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: Colors.white.withOpacity(0.06),
                  prefixIcon: Icon(
                    _private ? Icons.lock_rounded : Icons.public_rounded,
                    size: 16,
                    color: _private ? Colors.tealAccent : Colors.white38,
                  ),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_loading)
                        const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2))
                      else
                        IconButton(
                          icon: const Icon(Icons.refresh, size: 18),
                          onPressed: () => browser.reload(),
                        ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 16),
                        onPressed: () => _navigate(provider.engine.searchUrl('')),
                      ),
                    ],
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                ),
                onSubmitted: _navigate,
              ),
              actions: [
                PopupMenuButton<String>(
                  tooltip: 'Opções',
                  color: const Color(0xFF2A2A2A),
                  onSelected: (action) {
                    switch (action) {
                      case 'desktop':
                        setState(() => _desktopMode = !_desktopMode);
                        _reloadWithUa();
                        break;
                      case 'favorite':
                        provider.addFavorite(_currentUrl, _currentTitle);
                        _info('Adicionado aos favoritos.');
                        break;
                      case 'history':
                        _openHistorySheet(context);
                        break;
                      case 'home':
                        setState(() => _controller = null);
                        break;
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'desktop',
                      child: Row(children: [
                        Icon(_desktopMode ? Icons.check_box : Icons.check_box_outline_blank,
                            size: 18, color: Colors.white54),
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
              bottom: _loading && _loadProgress < 100
                  ? PreferredSize(
                      preferredSize: const Size.fromHeight(2),
                      child: LinearProgressIndicator(
                        value: _loadProgress / 100,
                        minHeight: 2,
                        backgroundColor: Colors.transparent,
                      ),
                    )
                  : null,
            ),
      body: _isHome
          ? _buildHome(provider)
          : SafeArea(
              child: Column(
                children: [
                  Expanded(child: WebViewWidget(controller: browser!)),
                  _bottomNav(browser),
                ],
              ),
            ),
    );
  }

  bool get _isHome => _controller == null;

  // ---------------------------------------------------------------------------
  // Página inicial do navegador
  // ---------------------------------------------------------------------------

  Widget _buildHome(BrowserProvider provider) {
    final recents = provider.recentHosts;
    final favs = provider.favorites.take(8).toList();

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Busca
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _urlController,
                  decoration: InputDecoration(
                    hintText: 'Pesquisar ou digitar endereço…',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                    isDense: true,
                    filled: true,
                    fillColor: Colors.white.withOpacity(0.05),
                  ),
                  onSubmitted: _navigate,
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
                _private ? 'Modo privado ativo — nada fica salvo' : 'Ativar modo privado',
                style: TextStyle(
                  fontSize: 11.5,
                  color: _private ? Colors.tealAccent : Colors.white38,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Atalhos de serviços de streaming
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

          // Favoritos
          if (favs.isNotEmpty) ...[
            Row(
              children: [
                const Icon(Icons.star_rounded, size: 16, color: Colors.amberAccent),
                const SizedBox(width: 6),
                const Text('Favoritos', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const Spacer(),
                TextButton(
                  onPressed: () => _openHistorySheet(context, initialTab: 1),
                  child: const Text('Gerenciar', style: TextStyle(fontSize: 11)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ...[
              for (final f in favs)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.star_border_rounded, color: Colors.amberAccent, size: 20),
                  title: Text(f.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13)),
                  subtitle: Text(f.host, style: const TextStyle(fontSize: 10.5, color: Colors.white38)),
                  trailing: IconButton(
                    icon: const Icon(Icons.close, size: 16, color: Colors.white24),
                    onPressed: () => provider.removeFavorite(f.url),
                  ),
                  onTap: () => _navigate(f.url),
                ),
            ],
          ],

          // Recentes
          if (recents.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.history_rounded, size: 16, color: Colors.white38),
                const SizedBox(width: 6),
                const Text('Recentes', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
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
                    avatar: const Icon(Icons.public, size: 14, color: Colors.white38),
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

  // ---------------------------------------------------------------------------
  // Navegação inferior (webview)
  // ---------------------------------------------------------------------------

  Widget _bottomNav(WebViewController controller) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF161616),
        border: Border(top: BorderSide(color: Colors.white.withOpacity(0.08))),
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
                    if (await controller.canGoBack()) {
                      await controller.goBack();
                    }
                  }
                : null,
          ),
          IconButton(
            tooltip: 'Avançar',
            icon: const Icon(Icons.arrow_forward_rounded, color: Colors.white54),
            onPressed: () async {
              if (await controller.canGoForward()) await controller.goForward();
            },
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
              context.read<BrowserProvider>().addFavorite(_currentUrl, _currentTitle);
              _info('Adicionado aos favoritos.');
            },
          ),
          IconButton(
            tooltip: 'Histórico',
            icon: const Icon(Icons.history_rounded, color: Colors.white70),
            onPressed: () => _openHistorySheet(context),
          ),
          IconButton(
            tooltip: 'Página inicial',
            icon: const Icon(Icons.home_rounded, color: Colors.white70),
            onPressed: () => setState(() => _controller = null),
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
                      // Histórico
                      AnimatedBuilder(
                        animation: provider,
                        builder: (context, _) => Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              child: Row(
                                children: [
                                  Text('${provider.history.length} visitas',
                                      style: const TextStyle(
                                          fontSize: 11, color: Colors.white38)),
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
                                          leading: const Icon(Icons.public_rounded,
                                              size: 18, color: Colors.white24),
                                          title: Text(v.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style:
                                                  const TextStyle(fontSize: 13)),
                                          subtitle: Text(v.host,
                                              style: const TextStyle(
                                                  fontSize: 10.5,
                                                  color: Colors.white38)),
                                          trailing: IconButton(
                                            icon: const Icon(Icons.close,
                                                size: 15, color: Colors.white24),
                                            onPressed: () =>
                                                provider.removeHistoryEntry(v.url),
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
                      // Favoritos
                      AnimatedBuilder(
                        animation: provider,
                        builder: (context, _) =>
                            provider.favorites.isEmpty
                                ? const Center(
                                    child: Text('Sem favoritos.',
                                        style: TextStyle(color: Colors.white38)))
                                : ListView.builder(
                                    itemCount: provider.favorites.length,
                                    itemBuilder: (context, index) {
                                      final f = provider.favorites[index];
                                      return ListTile(
                                        dense: true,
                                        leading: const Icon(
                                            Icons.star_rounded,
                                            size: 18,
                                            color: Colors.amberAccent),
                                        title: Text(f.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style:
                                                const TextStyle(fontSize: 13)),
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
