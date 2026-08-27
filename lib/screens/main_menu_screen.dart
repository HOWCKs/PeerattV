import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/addon.dart';
import '../providers/addon_provider.dart';
import '../providers/channel_provider.dart';
import '../providers/license_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/m3u_playlist_provider.dart';
import '../utils/haptics.dart';
import '../utils/nav_sounds.dart';
import '../widgets/skeleton.dart';
import 'addons_screen.dart';
import 'settings_sheet.dart';
import 'browser_screen.dart';
import 'favorites_screen.dart';
import 'home_screen.dart';
import 'm3u_channel_browser_screen.dart';
import 'm3u_manager_screen.dart';

/// Tela inicial do PeerattV — menu principal estilo Kodi/Android TV.
///
/// Grid de "tiles" navegável por toque e por D-pad (controle remoto),
/// com badges em tempo real: canais iptv-org, listas M3U e add-ons.
class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({super.key});

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  Future<void> _bootstrap() async {
    if (!mounted) return;

    unawaited(context.read<SettingsProvider>().load());

    // iptv-org (com cache offline); carrega em background p/ badges do menu.
    final channelProvider = context.read<ChannelProvider>();
    if (channelProvider.state == ChannelLoadState.initial ||
        channelProvider.state == ChannelLoadState.error) {
      // ignora resultado: a TV ao Vivo recarrega ao abrir a seção
      unawaited(channelProvider.loadChannels());
    }

    final addonProvider = context.read<AddonProvider>();
    await addonProvider.load();

    if (!mounted) return;
    final m3uProvider = context.read<M3uPlaylistProvider>();
    await m3uProvider.loadPlaylists();

    if (!mounted) return;
    await _syncAddonsWithPlaylists(addonProvider, m3uProvider);

    // Auto-refresh de listas desatualizadas (> 6h) em background.
    if (!mounted) return;
    final now = DateTime.now();
    for (final p in m3uProvider.playlists) {
      final stale = p.lastUpdated == null ||
          now.difference(p.lastUpdated!) > const Duration(hours: 6);
      if (p.enabled && stale && !m3uProvider.isRefreshing(p.id)) {
        unawaited(m3uProvider.refreshPlaylist(p.id));
      }
    }
  }

  /// Garante que cada add-on habilitado tenha sua lista M3U correspondente,
  /// e que add-ons desabilitados/desinstalados não alimentem o app.
  Future<void> _syncAddonsWithPlaylists(
    AddonProvider addonProvider,
    M3uPlaylistProvider m3uProvider,
  ) async {
    final installedPlaylistAddons = addonProvider.installed
        .where((a) => a.type == AddonType.playlist)
        .toList();

    for (final addon in installedPlaylistAddons) {
      final playlist = m3uProvider.playlistById('addon:${addon.id}');
      final needsUpsert = playlist == null ||
          playlist.url != addon.url ||
          playlist.enabled != addon.enabled ||
          playlist.name != addon.name;
      if (needsUpsert) {
        await m3uProvider.upsertFromAddon(addon);
      }
    }

    // Remove listas de add-ons desinstalados.
    final addonIds = addonProvider.installed.map((a) => a.id).toSet();
    for (final p in m3uProvider.playlists) {
      final pid = p.addonId;
      if (pid != null && !addonIds.contains(pid)) {
        await m3uProvider.removeAddonPlaylist(pid);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF17131F), Color(0xFF121212), Color(0xFF0E0B14)],
          ),
        ),
        child: SafeArea(
          child: Consumer<ChannelProvider>(
            builder: (context, channels, _) {
              final firstLoad = (channels.state == ChannelLoadState.initial ||
                      channels.state == ChannelLoadState.loading) &&
                  channels.allChannels.isEmpty;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(context),
                  const SizedBox(height: 4),
                  Expanded(
                    child: firstLoad
                        ? const SkeletonMenuGrid()
                        : _buildMenuGrid(context),
                  ),
                  _buildFooter(context),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF7C4DFF), Color(0xFF512DA8)],
              ),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF7C4DFF).withOpacity(0.35),
                  blurRadius: 18,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(Icons.live_tv_rounded, color: Colors.white, size: 26),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'PeerattV',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                  color: Colors.white,
                ),
              ),
              Text(
                'IPTV • Add-ons • M3U',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white.withOpacity(0.55),
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Atualizar listas e canais',
            icon: const Icon(Icons.refresh, color: Colors.white70),
            onPressed: () {
              Haptics.light();
              context.read<ChannelProvider>().loadChannels(forceRefresh: true);
              context.read<M3uPlaylistProvider>().refreshAll();
            },
          ),
          const SettingsButton(),
          Consumer<LicenseProvider>(
            builder: (context, lic, _) {
              if (!lic.isTrialActive) return const SizedBox.shrink();
              final r = lic.trialRemaining;
              final h = r.inHours.toString().padLeft(2, '0');
              final m = r.inMinutes.remainder(60).toString().padLeft(2, '0');
              final s = r.inSeconds.remainder(60).toString().padLeft(2, '0');
              return Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.tealAccent.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: Colors.tealAccent.withOpacity(0.4)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.hourglass_top_rounded,
                          size: 13, color: Colors.tealAccent),
                      const SizedBox(width: 5),
                      Text(
                        '$h:$m:$s',
                        style: const TextStyle(
                            fontSize: 11.5,
                            color: Colors.tealAccent,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'monospace'),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMenuGrid(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final crossAxisCount = width < 560 ? 2 : (width < 960 ? 3 : 4);
        final tiles = _tiles(context);
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: GridView.count(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              crossAxisCount: crossAxisCount,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: width < 560 ? 1.45 : 1.75,
              children: tiles,
            ),
          ),
        );
      },
    );
  }

  List<Widget> _tiles(BuildContext context) {
    final base = <Widget>[
      Consumer<ChannelProvider>(
        builder: (context, provider, _) {
          final count = provider.allChannels.length;
          return MenuTile(
            icon: Icons.live_tv_rounded,
            title: 'TV ao Vivo',
            subtitle: count > 0 ? null : 'Canais abertos • iptv-org',
            subtitleWidget: count > 0
                ? AnimatedCount(
                    value: count,
                    formatter: (v) => '${_formatCount(v)} canais • iptv-org',
                  )
                : null,
            gradient: const [Color(0xFF7C4DFF), Color(0xFF4527A0)],
            onTap: () => _push(context, const HomeScreen()),
          );
        },
      ),
      Consumer<M3uPlaylistProvider>(
        builder: (context, provider, _) {
          final enabled = provider.enabledPlaylists.length;
          final total = provider.playlists.length;
          final channels = _formatCount(provider.totalChannels);
          return MenuTile(
            icon: Icons.playlist_add_check_rounded,
            title: 'Listas M3U',
            subtitle: total == 0
                ? 'Gerencie suas playlists'
                : '$enabled/$total ativas • $channels canais',
            gradient: const [Color(0xFF00897B), Color(0xFF004D40)],
            badge: total == 0 ? 'Novo' : null,
            onTap: () => _push(context, const M3uManagerScreen()),
          );
        },
      ),
      Consumer<AddonProvider>(
        builder: (context, provider, _) {
          final count = provider.installed.length;
          return MenuTile(
            icon: Icons.extension_rounded,
            title: 'Add-ons',
            subtitle: count == 0
                ? 'Instale listas e repositórios'
                : '$count instalado${count > 1 ? 's' : ''}',
            gradient: const [Color(0xFFEF6C00), Color(0xFFBF360C)],
            badge: count == 0 ? 'Novo' : null,
            onTap: () => _push(context, const AddonsScreen()),
          );
        },
      ),
      MenuTile(
        icon: Icons.favorite_rounded,
        title: 'Favoritos',
        subtitle: 'Seus canais salvos',
        gradient: const [Color(0xFFD81B60), Color(0xFF880E4F)],
        onTap: () => _push(context, const FavoritesScreen()),
      ),
      MenuTile(
        icon: Icons.public_rounded,
        title: 'Navegador',
        subtitle: 'Sites, streaming e pesquisas',
        gradient: const [Color(0xFF0288D1), Color(0xFF01579B)],
        onTap: () => _push(context, const BrowserScreen()),
      ),
      MenuTile(
        icon: Icons.grid_view_rounded,
        title: 'Canais das Listas',
        subtitle: 'Navegue pelos canais das suas M3U',
        gradient: const [Color(0xFF1E88E5), Color(0xFF0D47A1)],
        onTap: () => _push(context, const M3uChannelBrowserScreen()),
      ),
      MenuTile(
        icon: Icons.info_outline_rounded,
        title: 'Sobre',
        subtitle: 'Versão e avisos legais',
        gradient: const [Color(0xFF546E7A), Color(0xFF263238)],
        onTap: () => _showAbout(context),
      ),
    ];
    return [
      for (var i = 0; i < base.length; i++)
        StaggerIn(index: i, child: base[i]),
    ];
  }

  void _push(BuildContext context, Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  void _showAbout(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: 'PeerattV',
      applicationVersion: '1.1.0',
      applicationIcon: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF7C4DFF), Color(0xFF512DA8)]),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.live_tv_rounded, color: Colors.white),
      ),
      children: const [
        Text(
          'Aplicativo de IPTV legal construído com Flutter. Consome a API pública '
          'do iptv-org, listas M3U do usuário e um motor de add-ons estilo Kodi.',
          style: TextStyle(fontSize: 13),
        ),
        SizedBox(height: 8),
        Text(
          'Aviso legal: este app não hospeda nem redistribui conteúdo. Os canais '
          'do catálogo são públicos (iptv-org) e as listas/add-ons M3U são de '
          'responsabilidade de quem os instala. Verifique as licenças do conteúdo '
          'na sua jurisdição.',
          style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
        ),
      ],
    );
  }

  Widget _buildFooter(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Row(
        children: [
          Icon(Icons.verified_user_outlined, size: 13, color: Colors.white.withOpacity(0.35)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Apenas streams públicos e autorizados • listas M3U sob responsabilidade do operador',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: Colors.white.withOpacity(0.35)),
            ),
          ),
        ],
      ),
    );
  }

  String _formatCount(int n) {
    if (n >= 1000) {
      final v = (n / 1000).toStringAsFixed(1);
      return '${v.endsWith('.0') ? v.substring(0, v.length - 2) : v}k';
    }
    return '$n';
  }
}

/// Tile do menu com suporte a foco (D-pad de TV), gradiente e badge.
class MenuTile extends StatefulWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? subtitleWidget;
  final List<Color> gradient;
  final String? badge;
  final VoidCallback onTap;

  const MenuTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.subtitleWidget,
    required this.gradient,
    required this.onTap,
    this.badge,
  });

  @override
  State<MenuTile> createState() => _MenuTileState();
}

class _MenuTileState extends State<MenuTile> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final scale = _focused ? 1.035 : 1.0;
    return AnimatedScale(
      scale: scale,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          Haptics.light();
          widget.onTap();
        },
        onFocusChange: (f) {
          if (f) {
            Haptics.selection();
            NavSounds.tick();
          }
          setState(() => _focused = f);
        },
        overlayColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.pressed)
              ? Colors.white.withOpacity(0.08)
              : null,
        ),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: widget.gradient,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: _focused ? Colors.white : Colors.white12,
              width: _focused ? 2 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: widget.gradient.first.withOpacity(_focused ? 0.55 : 0.25),
                blurRadius: _focused ? 24 : 10,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                children: [
                  Icon(widget.icon, color: Colors.white, size: 30),
                  const Spacer(),
                  if (widget.badge != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.22),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        widget.badge!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
              const Spacer(),
              Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              if (widget.subtitleWidget != null)
                widget.subtitleWidget!
              else if (widget.subtitle != null)
                Text(
                  widget.subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white.withOpacity(0.75), fontSize: 11.5),
                ),
            ],
          ),
        ),
      ),
    );
  }
}


/// Entrada em cascata dos tiles (stagger de 40ms por índice).
class StaggerIn extends StatefulWidget {
  final int index;
  final Widget child;

  const StaggerIn({super.key, required this.index, required this.child});

  @override
  State<StaggerIn> createState() => _StaggerInState();
}

class _StaggerInState extends State<StaggerIn>
    with SingleTickerProviderStateMixin {
  // Sem timers externos: o stagger é feito via Interval na curva, o que
  // mantém o teste de widget livre de "pending timers".
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    final begin = (widget.index * 0.05).clamp(0.0, 0.6);
    final end = (begin + 0.4).clamp(0.0, 1.0);
    _fade = CurvedAnimation(
      parent: _controller,
      curve: Interval(begin, end, curve: Curves.easeOutCubic),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.10),
          end: Offset.zero,
        ).animate(_fade),
        child: widget.child,
      ),
    );
  }
}

/// Contador que "rola" de 0 até o valor (feedback de lista processada).
class AnimatedCount extends StatelessWidget {
  final int value;
  final String Function(int) formatter;

  const AnimatedCount({super.key, required this.value, required this.formatter});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value.toDouble()),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text(formatter(v.round())),
    );
  }
}
