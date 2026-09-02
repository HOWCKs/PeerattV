import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/m3u_channel.dart';
import '../models/m3u_playlist.dart';
import '../models/stream.dart';
import '../providers/m3u_playlist_provider.dart';
import '../services/xmltv_epg_service.dart';
import '../utils/haptics.dart';
import '../widgets/app_snackbars.dart';
import 'video_player_widget.dart';

/// Player de canais M3U com PlaybackGuard v2.
class M3uPlayerScreen extends StatefulWidget {
  final List<M3uChannel> channels;
  final int initialIndex;

  const M3uPlayerScreen({
    super.key,
    required this.channels,
    this.initialIndex = 0,
  });

  @override
  State<M3uPlayerScreen> createState() => _M3uPlayerScreenState();
}

class _M3uPlayerScreenState extends State<M3uPlayerScreen> {
  static const int _maxChannelsPerView = 300;

  late int _index;
  String? _error;
  bool _showControls = true;
  bool _firstFrame = false;

  bool _sideOpen = false;
  bool _sideEverOpened = false;
  String _sideQuery = '';

  bool _infoVisible = false;
  bool _infoDismissedByUser = false;
  int _infoKey = 0;

  bool _epgLoading = false;
  ChannelEpg? _currentEpg;

  @override
  void initState() {
    super.initState();
    _index = widget.channels.isEmpty
        ? 0
        : widget.initialIndex.clamp(0, widget.channels.length - 1);
    _applyCachedEpg();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showInfo();
    });
  }

  M3uChannel get _channel => widget.channels[_index];

  ChannelStream get _stream => ChannelStream(
        title: _channel.name,
        url: _channel.url,
        referrer: _channel.referrer,
        userAgent: _channel.userAgent,
      );

  M3uPlaylist? get _playlist => context.read<M3uPlaylistProvider>().playlistById(_channel.playlistId);

  void _showInfo() {
    if (!mounted) return;
    setState(() { _infoVisible = true; _infoKey++; });
  }

  void _hideInfo() {
    if (!mounted) return;
    setState(() => _infoVisible = false);
  }

  void _dismissInfo() {
    if (!mounted) return;
    setState(() { _infoVisible = false; _infoDismissedByUser = true; });
  }

  void _openSide() {
    if (!mounted) return;
    setState(() { _sideOpen = true; _sideEverOpened = true; _sideQuery = ''; });
  }

  void _closeSide() {
    if (!mounted) return;
    setState(() => _sideOpen = false);
  }

  void _switchTo(int newIndex) {
    if (newIndex < 0 || newIndex >= widget.channels.length) return;
    Haptics.channelTick();
    setState(() {
      _index = newIndex;
      _error = null;
      _showControls = true;
      _firstFrame = false;
    });
    _applyCachedEpg();
    _infoDismissedByUser = false;
    _showInfo();
  }

  void _applyCachedEpg() {
    final epg = context.read<M3uPlaylistProvider>().epgFor(_channel.playlistId);
    setState(() {
      _currentEpg = epg?.forChannel(
        tvgId: _channel.tvgId, tvgName: _channel.tvgId, channelName: _channel.name,
      );
    });
  }

  Future<void> _loadEpg() async {
    if (_epgLoading) return;
    final playlist = _playlist;
    final epgUrl = playlist?.epgUrl;
    if (epgUrl == null || epgUrl.isEmpty) {
      AppSnack.info(context, 'Esta lista não tem EPG configurado.');
      return;
    }
    setState(() => _epgLoading = true);
    showDialog<void>(
      context: context, barrierDismissible: false,
      builder: (ctx) => const AlertDialog(
        title: Text('Carregando guia (EPG)…'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          CircularProgressIndicator(),
          SizedBox(height: 12),
          Text('Processando…', style: TextStyle(fontSize: 12.5, color: Colors.white60)),
        ]),
      ),
    );
    try {
      final service = XmltvEpgService();
      final result = await service.loadNowNext(epgUrl);
      service.dispose();
      if (!mounted) return;
      context.read<M3uPlaylistProvider>().setEpg(_channel.playlistId, result);
      _applyCachedEpg();
      _showInfo();
      Navigator.pop(context);
      AppSnack.success(context, 'Guia carregado: ${result.byChannel.length} canais.');
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context);
      AppSnack.error(context, 'Falha ao carregar o EPG: $e');
    } finally {
      if (mounted) setState(() => _epgLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _showControls = !_showControls),
        onHorizontalDragStart: (details) {
          if (details.localPosition.dx < 40) _openSide();
        },
        child: Stack(
          children: [
            Center(
              child: _error == null
                  ? VideoPlayerWidget(
                      key: ValueKey(_channel.id),
                      stream: _stream,
                      isLive: _channel.isLive,
                      hideChewieControls: true,
                      onError: (message) {
                        if (mounted) setState(() => _error = message);
                      },
                      onFirstFrame: () {
                        if (mounted) setState(() => _firstFrame = true);
                      },
                    )
                  : _errorView(),
            ),
            _topBar(),
            _liveBadge(),
            if (_showControls) _bottomBar(),
            _infoBanner(),
            _sideScrim(),
            _sidePanel(),
            _connectingOverlay(),
          ],
        ),
      ),
    );
  }

  Widget _topBar() {
    return Positioned(
      top: 0, left: 0, right: 0,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 200),
        offset: _showControls ? Offset.zero : const Offset(0, -1),
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                colors: [Colors.black87, Colors.transparent])),
          padding: const EdgeInsets.fromLTRB(4, 8, 12, 20),
          child: SafeArea(
            bottom: false,
            child: Row(
              children: [
                BackButton(color: Colors.white),
                const SizedBox(width: 4),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_channel.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                    Text('${_channel.playlistName}${_channel.group != null ? ' • ${_channel.group}' : ''}',
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white60, fontSize: 11)),
                  ]),
                ),
                IconButton(tooltip: 'Canais por categoria',
                    icon: const Icon(Icons.menu_open_rounded, color: Colors.white),
                    onPressed: _openSide),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _liveBadge() {
    final live = _channel.isLive;
    return Positioned(
      top: MediaQuery.of(context).padding.top + 64, right: 12,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: live ? Colors.redAccent.withOpacity(0.9) : Colors.black.withOpacity(0.6),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withOpacity(0.15))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (live)
            Container(width: 7, height: 7, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle))
          else
            const Icon(Icons.movie_creation_outlined, size: 12, color: Colors.white70),
          const SizedBox(width: 6),
          Text(live ? 'AO VIVO' : 'VOD', style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold, letterSpacing: 0.6)),
        ]),
      ),
    );
  }

  Widget _infoBanner() {
    final now = DateTime.now();
    final epg = _currentEpg;
    final progress = epg?.now?.progress(now);
    final autoHide = !_infoDismissedByUser && epg?.now == null;

    return Positioned(
      left: 12, right: 12, bottom: 100,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: _infoVisible
            ? TweenAnimationBuilder<double>(
                key: ValueKey('$_infoKey-$_index-$autoHide'),
                tween: Tween(begin: autoHide ? 0.0 : 1.0, end: 1.0),
                duration: const Duration(seconds: 8),
                onEnd: autoHide ? _hideInfo : null,
                builder: (context, value, child) => Column(
                  mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    child!,
                    if (autoHide) ...[
                      const SizedBox(height: 3),
                      FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: (1 - value).clamp(0.0, 1.0),
                        child: Container(height: 2, color: Colors.white.withOpacity(0.35))),
                    ],
                  ],
                ),
                child: GestureDetector(
                  onTap: _currentEpg?.now != null ? () {} : null,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(12, 8, 6, 10),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.72),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withOpacity(0.12))),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Row(children: [
                        Container(width: 8, height: 8, decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle)),
                        const SizedBox(width: 8),
                        Expanded(child: Text(_channel.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5))),
                        if (_channel.group != null)
                          Flexible(child: Text(_channel.group!, maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white54, fontSize: 11))),
                        GestureDetector(onTap: _dismissInfo, behavior: HitTestBehavior.opaque,
                            child: const Padding(padding: EdgeInsets.all(2),
                                child: Icon(Icons.close_rounded, color: Colors.white38, size: 16))),
                      ]),
                      if (epg?.now != null) ...[
                        const SizedBox(height: 6),
                        Text('Agora: ${epg!.now!.title}', maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 12.5)),
                        const SizedBox(height: 4),
                        Row(children: [
                          Expanded(child: LinearProgressIndicator(value: progress, minHeight: 3,
                              backgroundColor: Colors.white24,
                              valueColor: const AlwaysStoppedAnimation(Colors.deepPurpleAccent))),
                          const SizedBox(width: 8),
                          Text(epg.now!.remainingLabel(now) ?? '',
                              style: const TextStyle(color: Colors.white54, fontSize: 10.5)),
                        ]),
                        if (epg.next != null)
                          Padding(padding: const EdgeInsets.only(top: 4),
                              child: Text('A seguir: ${epg.next!.title}', maxLines: 1, overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white54, fontSize: 11.5))),
                      ] else if (_playlist?.epgUrl != null)
                        const Padding(padding: EdgeInsets.only(top: 6),
                            child: Text('Toque em 📅 para carregar o guia.',
                                style: TextStyle(color: Colors.white38, fontSize: 11))),
                    ]),
                  ),
                ),
              )
            : const SizedBox.shrink(),
      ),
    );
  }

  Widget _bottomBar() {
    final hasPrev = _index > 0;
    final hasNext = _index < widget.channels.length - 1;
    final playlist = _playlist;

    return Positioned(
      bottom: 0, left: 0, right: 0,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter,
              colors: [Colors.black87, Colors.transparent])),
        padding: const EdgeInsets.fromLTRB(12, 24, 12, 10),
        child: SafeArea(
          top: false,
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            IconButton(tooltip: 'Canal anterior', onPressed: hasPrev ? () => _switchTo(_index - 1) : null,
                icon: const Icon(Icons.skip_previous_rounded, color: Colors.white, size: 30)),
            Text('Canal ${_index + 1} de ${widget.channels.length}',
                style: const TextStyle(color: Colors.white70, fontSize: 11)),
            IconButton(
                tooltip: playlist?.epgUrl != null ? 'Carregar guia (EPG)' : 'Sem EPG configurado',
                onPressed: _epgLoading ? null : _loadEpg,
                icon: _epgLoading
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(Icons.calendar_month_rounded,
                        color: playlist?.epgUrl != null ? Colors.tealAccent : Colors.white24, size: 24)),
            IconButton(tooltip: 'Próximo canal', onPressed: hasNext ? () => _switchTo(_index + 1) : null,
                icon: const Icon(Icons.skip_next_rounded, color: Colors.white, size: 30)),
          ]),
        ),
      ),
    );
  }

  Widget _sideScrim() {
    return Positioned.fill(
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: _sideOpen ? 1 : 0,
        child: IgnorePointer(
          ignoring: !_sideOpen,
          child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _closeSide,
              child: Container(color: Colors.black.withOpacity(0.45))),
        ),
      ),
    );
  }

  Widget _sidePanel() {
    final sideWidth = math.min(MediaQuery.of(context).size.width * 0.82, 340.0);
    return Positioned(
      top: 0, bottom: 0, left: 0, width: sideWidth,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        offset: _sideOpen ? Offset.zero : const Offset(-1.2, 0),
        child: IgnorePointer(
          ignoring: !_sideOpen,
          child: _sideEverOpened
              ? GestureDetector(
                  onHorizontalDragEnd: (details) {
                    if ((details.primaryVelocity ?? 0) < -250) _closeSide();
                  },
                  child: Material(elevation: 8, color: const Color(0xF2101014),
                      child: SafeArea(top: false, child: _sideContent())),
                )
              : const SizedBox.shrink(),
        ),
      ),
    );
  }

  Widget _sideContent() {
    final categories = <String, List<int>>{};
    for (var i = 0; i < widget.channels.length; i++) {
      final g = widget.channels[i].group?.isNotEmpty == true ? widget.channels[i].group! : 'Sem categoria';
      categories.putIfAbsent(g, () => []).add(i);
    }
    final sortedCategories = categories.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    final currentGroup = _channel.group?.isNotEmpty == true ? _channel.group! : 'Sem categoria';

    return Column(
      children: [
        Padding(padding: const EdgeInsets.fromLTRB(12, 10, 8, 0),
          child: Row(children: [
            const Expanded(child: Text('Canais', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16))),
            Text('${widget.channels.length}', style: const TextStyle(color: Colors.white38, fontSize: 11)),
            IconButton(tooltip: 'Fechar', icon: const Icon(Icons.close, color: Colors.white54, size: 20), onPressed: _closeSide),
          ])),
        Padding(padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
          child: TextField(
            onChanged: (v) => setState(() => _sideQuery = v),
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search, size: 18),
              hintText: 'Buscar canal…', isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))))),
        Expanded(
          child: _sideQuery.isNotEmpty
              ? SingleChildScrollView(child: _sideChannelList(_filteredIndices(), showCategory: true))
              : ListView.builder(padding: const EdgeInsets.only(bottom: 12), itemCount: sortedCategories.length,
                  itemBuilder: (context, index) {
                    final category = sortedCategories[index];
                    final indices = categories[category]!;
                    return ExpansionTile(
                      initiallyExpanded: category == currentGroup,
                      tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                      childrenPadding: EdgeInsets.zero,
                      collapsedBackgroundColor: Colors.white.withOpacity(0.03),
                      backgroundColor: Colors.white.withOpacity(0.05),
                      iconColor: Colors.deepPurpleAccent, collapsedIconColor: Colors.white38,
                      title: Text(category, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w600)),
                      trailing: Text('${indices.length}', style: const TextStyle(fontSize: 11, color: Colors.white38)),
                      children: [_sideChannelList(indices, showCategory: false)],
                    );
                  }),
        ),
      ],
    );
  }

  List<int> _filteredIndices() {
    final q = _sideQuery.toLowerCase();
    final out = <int>[];
    for (var i = 0; i < widget.channels.length; i++) {
      final c = widget.channels[i];
      if (c.name.toLowerCase().contains(q) || (c.group?.toLowerCase().contains(q) ?? false)) {
        out.add(i);
        if (out.length >= 300) break;
      }
    }
    return out;
  }

  Widget _sideChannelList(List<int> indices, {required bool showCategory}) {
    if (indices.isEmpty) {
      return const Padding(padding: EdgeInsets.all(16),
          child: Text('Nada encontrado.', style: TextStyle(color: Colors.white38, fontSize: 12)));
    }
    final shown = indices.length > _maxChannelsPerView ? indices.sublist(0, _maxChannelsPerView) : indices;
    final hidden = indices.length - shown.length;

    return Column(mainAxisSize: MainAxisSize.min, children: [
      for (final idx in shown)
        ListTile(
          dense: true, selected: idx == _index, selectedTileColor: Colors.deepPurple.withOpacity(0.25),
          leading: idx == _index
              ? const Icon(Icons.play_arrow_rounded, color: Colors.deepPurpleAccent, size: 20)
              : const Icon(Icons.tv_rounded, color: Colors.white24, size: 18),
          title: Text(widget.channels[idx].name, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: idx == _index ? Colors.deepPurpleAccent : Colors.white)),
          subtitle: showCategory && widget.channels[idx].group != null
              ? Text(widget.channels[idx].group!, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, color: Colors.white38))
              : null,
          onTap: () => _switchTo(idx),
        ),
      if (hidden > 0)
        Padding(padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
            child: Text('… e mais $hidden canais (use a busca)',
                style: const TextStyle(fontSize: 11, color: Colors.white38))),
    ]);
  }

  Widget _connectingOverlay() {
    if (_firstFrame || _error != null) return const SizedBox.shrink();
    final playlist = context.watch<M3uPlaylistProvider>().playlistById(_channel.playlistId);
    final listOk = playlist != null && playlist.channelCount > 0 && playlist.lastError == null;
    final diagnostic = listOk
        ? 'A lista carregou bem — a lentidão é do stream/servidor.'
        : 'Sua lista ainda está carregando ou falhou. Verifique o Gerenciador.';

    return Positioned.fill(
      child: Container(
        color: Colors.black87,
        child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.tv_rounded, size: 52, color: Colors.deepPurpleAccent.withOpacity(0.7)),
          const SizedBox(height: 16),
          const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2)),
          const SizedBox(height: 14),
          const Text('Carregando stream (buffer 10 min)…',
              style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text('Preparando buffer anti-travamento',
              style: TextStyle(color: Colors.white.withOpacity(0.3), fontSize: 11)),
          const SizedBox(height: 16),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1), duration: const Duration(seconds: 12),
            builder: (context, value, _) => value >= 1
                ? Container(margin: const EdgeInsets.symmetric(horizontal: 32), padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Colors.amber.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.amber.withOpacity(0.35))),
                    child: Row(children: [
                      const Icon(Icons.info_outline_rounded, size: 18, color: Colors.amberAccent),
                      const SizedBox(width: 10),
                      Expanded(child: Text(diagnostic,
                          style: const TextStyle(fontSize: 11.5, color: Colors.white70, height: 1.4))),
                    ]))
                : const SizedBox.shrink(),
          ),
        ])),
      ),
    );
  }

  Widget _errorView() {
    return Padding(padding: const EdgeInsets.all(28),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 52),
        const SizedBox(height: 12),
        const Text('Não foi possível reproduzir este canal',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
        const SizedBox(height: 6),
        Text(_error ?? 'O stream pode estar offline.', textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white54, fontSize: 12)),
        const SizedBox(height: 18),
        Wrap(spacing: 10, children: [
          OutlinedButton.icon(style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
              icon: const Icon(Icons.refresh), label: const Text('Tentar de novo'),
              onPressed: () => setState(() => _error = null)),
          FilledButton.icon(icon: const Icon(Icons.skip_next_rounded), label: const Text('Próximo canal'),
              onPressed: _index < widget.channels.length - 1 ? () => _switchTo(_index + 1) : null),
        ]),
      ]),
    );
  }
}

class _EpgProgress {
  final String phase;
  final double? fraction;
  const _EpgProgress(this.phase, this.fraction);
}
