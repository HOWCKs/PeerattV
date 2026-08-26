import 'package:flutter/material.dart';

import '../models/m3u_channel.dart';
import '../models/stream.dart';
import 'video_player_widget.dart';

/// Player de canais vindos de listas M3U.
///
/// Reutiliza o [VideoPlayerWidget] (chewie) com os headers HTTP da entrada
/// (#EXTVLCOPT / atributos do EXTINF) e permite navegar entre os canais da
/// mesma lista/grupo sem sair da tela.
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
  late int _index;
  late PlayerAspectRatioMode _aspectMode;
  String? _error;
  bool _showControls = true;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.channels.isEmpty ? 0 : widget.channels.length - 1);
    _aspectMode = PlayerAspectRatioMode.fit16x9;
  }

  M3uChannel get _channel => widget.channels[_index];

  ChannelStream get _stream => ChannelStream(
        title: _channel.name,
        url: _channel.url,
        referrer: _channel.referrer,
        userAgent: _channel.userAgent,
      );

  void _switchTo(int newIndex) {
    if (newIndex < 0 || newIndex >= widget.channels.length) return;
    setState(() {
      _index = newIndex;
      _error = null;
      _showControls = true;
    });
  }

  void _cycleAspect() {
    final modes = PlayerAspectRatioMode.values;
    setState(() {
      _aspectMode = modes[(_aspectMode.index + 1) % modes.length];
    });
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: _toggleControls,
        behavior: HitTestBehavior.opaque,
        child: Stack(
          children: [
            Center(
              child: _error == null
                  ? VideoPlayerWidget(
                      key: ValueKey(_channel.id),
                      stream: _stream,
                      aspectRatioMode: _aspectMode,
                      onError: (message) {
                        if (mounted) setState(() => _error = message);
                      },
                    )
                  : _errorView(),
            ),
            _topBar(),
            if (_showControls) _bottomBar(),
          ],
        ),
      ),
    );
  }

  Widget _topBar() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 200),
        offset: _showControls ? Offset.zero : const Offset(0, -1),
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.black87, Colors.transparent],
            ),
          ),
          padding: const EdgeInsets.fromLTRB(4, 8, 12, 20),
          child: SafeArea(
            bottom: false,
            child: Row(
              children: [
                BackButton(color: Colors.white),
                const SizedBox(width: 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _channel.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        '${_channel.playlistName}${_channel.group != null ? ' • ${_channel.group}' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white60, fontSize: 11),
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

  Widget _bottomBar() {
    final hasPrev = _index > 0;
    final hasNext = _index < widget.channels.length - 1;
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [Colors.black87, Colors.transparent],
          ),
        ),
        padding: const EdgeInsets.fromLTRB(12, 24, 12, 10),
        child: SafeArea(
          top: false,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                tooltip: 'Canal anterior',
                onPressed: hasPrev ? () => _switchTo(_index - 1) : null,
                icon: const Icon(Icons.skip_previous_rounded, color: Colors.white, size: 30),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Canal ${_index + 1} de ${widget.channels.length}',
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                  const SizedBox(height: 4),
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white.withOpacity(0.14),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    onPressed: _cycleAspect,
                    child: Text(
                      _aspectMode.label,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                ],
              ),
              IconButton(
                tooltip: 'Próximo canal',
                onPressed: hasNext ? () => _switchTo(_index + 1) : null,
                icon: const Icon(Icons.skip_next_rounded, color: Colors.white, size: 30),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _errorView() {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 52),
          const SizedBox(height: 12),
          const Text(
            'Não foi possível reproduzir este canal',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 6),
          Text(
            _error ?? 'O stream pode estar offline, protegido por DRM ou o formato não é suportado.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
                icon: const Icon(Icons.refresh),
                label: const Text('Tentar de novo'),
                onPressed: () => setState(() {
                  _error = null;
                }),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.skip_next_rounded),
                label: const Text('Próximo canal'),
                onPressed: _index < widget.channels.length - 1
                    ? () => _switchTo(_index + 1)
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
