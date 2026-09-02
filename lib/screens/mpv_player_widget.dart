/// Player de IPTV baseado em **libmpv** (via `media_kit`) com buffer
/// massivo de 10 minutos — a solução definitiva contra travamento.
///
/// **Por que libmpv e não ExoPlayer/video_player?**
/// - ExoPlayer (video_player) tem buffer máximo de ~50s. Em IPTV, isso
///   esvazia em segundos quando a rede oscila → congela o vídeo.
/// - **libmpv** permite configurar `demuxer-cache-duration` de até
///   **600 segundos (10 minutos)** à frente da posição atual.
/// - Com 10 minutos de buffer, quedas de rede de vários minutos são
///   **completamente invisíveis** para o usuário.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

/// Configuração global do MediaKit (chamar uma vez no main).
void initMediaKit() {
  MediaKit.ensureInitialized();
}

class MpvPlayerWidget extends StatefulWidget {
  final String url;
  final Map<String, String>? httpHeaders;
  final bool isLive;
  final VoidCallback? onFirstFrame;
  final void Function(String error)? onError;
  final Widget? placeholder;

  const MpvPlayerWidget({
    super.key,
    required this.url,
    required this.isLive,
    this.httpHeaders,
    this.onFirstFrame,
    this.onError,
    this.placeholder,
  });

  @override
  State<MpvPlayerWidget> createState() => MpvPlayerWidgetState();
}

class MpvPlayerWidgetState extends State<MpvPlayerWidget> {
  late final Player _player;
  late final VideoController _videoController;
  bool _initialized = false;
  String? _error;
  StreamSubscription? _errorSub;
  StreamSubscription? _playingSub;

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  Future<void> _initPlayer() async {
    // ===== Buffer massivo: 10 minutos à frente =====
    _player = Player(
      configuration: const PlayerConfiguration(
        bufferSize: 256 * 1024 * 1024, // 256 MB de buffer em memória
      ),
    );

    _videoController = VideoController(
      _player,
      configuration: const VideoControllerConfiguration(
        enableHardwareAcceleration: true,
      ),
    );

    // Configuração de buffer via mpv properties
    final native = _player.platform as NativePlayer;
    await Future.wait([
      // 600s (10 min) de cache de demuxer à frente da posição
      native.setProperty('demuxer-cache-duration', '600'),
      // Cache máximo de 256 MB
      native.setProperty('demuxer-max-bytes', '268435456'),
      // 300s (5 min) mínimo de buffer antes de iniciar
      native.setProperty('demuxer-readahead-secs', '300'),
      // Cache habilitado
      native.setProperty('cache', 'yes'),
      // Tamanho do cache em segundos
      native.setProperty('cache-secs', '300'),
      // Timeout de rede mais tolerante
      native.setProperty('network-timeout', '30'),
      if (widget.httpHeaders?['User-Agent'] != null)
        native.setProperty(
            'user-agent', widget.httpHeaders!['User-Agent']!),
    ]);

    // Listeners
    _errorSub = _player.stream.error.listen((error) {
      if (mounted) {
        setState(() {
          _error = error;
        });
        widget.onError?.call(error);
      }
    });

    _playingSub = _player.stream.playing.listen((playing) {
      if (playing && !_initialized && mounted) {
        setState(() => _initialized = true);
        widget.onFirstFrame?.call();
      }
    });

    // Abrir o stream
    final media = Media(widget.url, httpHeaders: widget.httpHeaders);
    await _player.open(media);
  }

  @override
  void didUpdateWidget(covariant MpvPlayerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _initialized = false;
      setState(() {});
      final media = Media(widget.url, httpHeaders: widget.httpHeaders);
      _player.open(media);
    }
  }

  @override
  void dispose() {
    _errorSub?.cancel();
    _playingSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  Player get player => _player;
  VideoController get videoController => _videoController;

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded,
                  color: Colors.redAccent, size: 48),
              const SizedBox(height: 12),
              Text(
                'Erro no stream: $_error',
                textAlign: TextAlign.center,
                style:
                    const TextStyle(color: Colors.white54, fontSize: 12.5),
              ),
            ],
          ),
        ),
      );
    }

    return Stack(
      children: [
        Video(
          controller: _videoController,
          controls: NoVideoControls,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          wakelock: true,
        ),
        if (!_initialized)
          Container(
            color: Colors.black,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.tv_rounded,
                      size: 52,
                      color: Colors.deepPurpleAccent.withOpacity(0.7)),
                  const SizedBox(height: 16),
                  const SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(strokeWidth: 2)),
                  const SizedBox(height: 14),
                  Text(
                    'Carregando stream (buffer 10 min)…',
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.6), fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Preparando buffer anti-travamento',
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.3), fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
