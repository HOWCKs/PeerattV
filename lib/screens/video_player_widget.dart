import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import '../models/stream.dart';
import '../services/playback_guard.dart';
import '../utils/player_error_helper.dart';

enum PlayerAspectRatioMode {
  fit16x9('16:9 (Padrão)', 16 / 9, BoxFit.contain),
  fit4x3('4:3 (Clássico)', 4 / 3, BoxFit.contain),
  fill('Preencher (Zoom)', null, BoxFit.cover),
  stretch('Esticar', null, BoxFit.fill),
  contain('Ajustar Original', null, BoxFit.contain);

  final String label;
  final double? ratio;
  final BoxFit fit;

  const PlayerAspectRatioMode(this.label, this.ratio, this.fit);
}

class VideoPlayerWidget extends StatefulWidget {
  final ChannelStream stream;
  final Function(String)? onError;
  final PlayerAspectRatioMode aspectRatioMode;
  /// Disparado quando o primeiro frame é renderizado (stream "no ar").
  final VoidCallback? onFirstFrame;
  /// Entrega o controller para a tela pai (seek, posição etc.).
  final ValueChanged<VideoPlayerController>? onControllerReady;
  /// Transmissão ao vivo: ativa recuperação automática e UI de live.
  final bool isLive;
  /// Oculta os controles do chewie (a tela pai desenha os seus).
  final bool hideChewieControls;

  const VideoPlayerWidget({
    super.key,
    required this.stream,
    this.onError,
    this.aspectRatioMode = PlayerAspectRatioMode.fit16x9,
    this.onFirstFrame,
    this.onControllerReady,
    this.isLive = false,
    this.hideChewieControls = false,
  });

  @override
  State<VideoPlayerWidget> createState() => _VideoPlayerWidgetState();
}

class _VideoPlayerWidgetState extends State<VideoPlayerWidget> {
  VideoPlayerController? _videoController;
  ChewieController? _chewieController;
  bool _isInitialized = false;
  bool _hasError = false;
  String? _errorMessage;
  bool _isBuffering = false;

  // ---- PlaybackGuard v2: resiliência multi-camada ----
  PlaybackGuard? _guard;

  /// Watchdog universal: roda para LIVE e VOD.
  ///
  /// Nível 1 (leve): posição parada sem buffering → play() de novo.
  /// Nível 2 (médio): parado com buffering por >12s → seek mínimo que força
  ///   o demux a retomar (VOD) ou volta à borda (live).
  /// Nível 3 (peso): parado por >25s → reload completo do stream.
  Future<void> _reloadLive() async {
    final url = widget.stream.url;
    final headers = <String, String>{};
    if (widget.stream.userAgent != null) {
      headers['User-Agent'] = widget.stream.userAgent!;
    }
    if (widget.stream.referrer != null) {
      headers['Referer'] = widget.stream.referrer!;
    }
    _disposeControllers();
    if (!mounted) return;
    setState(() {
      _hasError = false;
      _errorMessage = null;
      _isInitialized = false;
      _isBuffering = true;
    });
    await Future.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    try {
      final uri = Uri.parse(url);
      final controller =
          VideoPlayerController.networkUrl(uri, httpHeaders: headers);
      _videoController = controller;
      widget.onControllerReady?.call(controller);
      await controller.initialize();
      if (!mounted) return;
      _createChewieController();
      _guard?.attach(controller, isLive: widget.isLive);
      setState(() {
        _isInitialized = true;
        _isBuffering = false;
      });
      widget.onFirstFrame?.call();
    } catch (_) {
      if (mounted) {
        setState(() {
          _isBuffering = false;
        });
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _guard = PlaybackGuard(
      onStage: (stage) {
      },
      onRecovery: (level) {
        if (mounted) setState(() => _isBuffering = true);
      },
      onFatal: (message) {
        if (mounted) {
          setState(() {
            _hasError = true;
            _errorMessage = message;
            _isBuffering = false;
          });
          widget.onError?.call(message);
        }
      },
      // _reloadLive disponível para recuperação manual se necessário,
      // reloadLive é usado internamente pelo guard
    );
    _initializePlayer();
  }

  @override
  void didUpdateWidget(covariant VideoPlayerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isLive != widget.isLive) {
      if (widget.isLive) {
      } else {
        _guard?.detach();
      }
    }
    if (oldWidget.stream.url != widget.stream.url) {
      _disposeControllers();
      _initializePlayer();
    } else if (oldWidget.aspectRatioMode != widget.aspectRatioMode) {
      // Re-configure chewie aspect ratio
      _updateChewieRatio();
    }
  }

  void _updateChewieRatio() {
    if (_videoController != null && _isInitialized) {
      setState(() {
        _chewieController?.dispose();
        _createChewieController();
      });
    }
  }

  @override
  void dispose() {
    _guard?.detach();
    _disposeControllers();
    super.dispose();
  }

  void _disposeControllers() {
    _chewieController?.dispose();
    _videoController?.dispose();
    _chewieController = null;
    _videoController = null;
  }

  Future<void> _initializePlayer() async {
    setState(() {
      _isInitialized = false;
      _hasError = false;
      _errorMessage = null;
      _isBuffering = true;
    });

    try {
      final uri = Uri.parse(widget.stream.url);
      if (uri.scheme != 'http' && uri.scheme != 'https') {
        throw Exception('URL inválida: ${widget.stream.url}');
      }

      // Prepare headers if needed
      final Map<String, String> headers = {};
      // User-Agent SEMPRE presente: o padrão do ExoPlayer (Dalvik) é
      // bloqueado por muitos servidores IPTV.
      headers['User-Agent'] =
          (widget.stream.userAgent != null && widget.stream.userAgent!.isNotEmpty)
              ? widget.stream.userAgent!
              : 'PeerattV/1.3 (IPTV; Android)';

      if (widget.stream.referrer != null && widget.stream.referrer!.isNotEmpty) {
        headers['Referer'] = widget.stream.referrer!;
        headers['Referrer'] = widget.stream.referrer!;
      }

      final controller =
          VideoPlayerController.networkUrl(uri, httpHeaders: headers);

      _videoController = controller;
      widget.onControllerReady?.call(controller);

      _videoController!.addListener(() {
        final value = _videoController!.value;
        if (value.hasError) {
          final raw = value.errorDescription ?? 'Erro desconhecido no player';
          if (!_hasError) {
            final friendly = friendlyPlayerError(raw);
            final detail = compactTechnicalDetail(raw);
            setState(() {
              _hasError = true;
              _errorMessage = friendly;
              _isBuffering = false;
            });
            widget.onError?.call(
              detail.isEmpty ? friendly : '$friendly\n\nDetalhe: $detail',
            );
          }
        }
        if (mounted) {
          setState(() {
            _isBuffering = value.isBuffering;
          });
        }
      });

      await _videoController!.initialize();

      if (!mounted) return;

      _createChewieController();

      setState(() {
        _isInitialized = true;
        _isBuffering = false;
      });
      widget.onFirstFrame?.call();
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString();
      setState(() {
        _hasError = true;
        _errorMessage = msg;
        _isBuffering = false;
      });
      widget.onError?.call(msg);
    }
  }

  void _createChewieController() {
    final double targetRatio = widget.aspectRatioMode.ratio ??
        (_videoController!.value.aspectRatio > 0 ? _videoController!.value.aspectRatio : 16 / 9);

    _guard?.detach();
    _chewieController = ChewieController(
      videoPlayerController: _videoController!,
      autoPlay: true,
      looping: false,
      isLive: widget.isLive,
      allowFullScreen: true,
      allowMuting: true,
      showControls: !widget.hideChewieControls,
      // Menos agressivo ao pausar em stalls de rede: o watchdog cuida.
      autoInitialize: true,
      showOptions: true,
      aspectRatio: targetRatio,
      materialProgressColors: ChewieProgressColors(
        playedColor: Colors.deepPurpleAccent,
        handleColor: Colors.deepPurpleAccent,
        backgroundColor: Colors.white24,
        bufferedColor: Colors.white38,
      ),
      placeholder: Container(
        color: Colors.black,
        child: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text('Iniciando stream...', style: TextStyle(color: Colors.white70, fontSize: 13)),
            ],
          ),
        ),
      ),
      errorBuilder: (context, errorMessage) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
                const SizedBox(height: 12),
                const Text('Erro ao reproduzir', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(errorMessage, style: const TextStyle(color: Colors.white70, fontSize: 12), textAlign: TextAlign.center),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _retry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Tentar novamente'),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.deepPurple, foregroundColor: Colors.white),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _retry() {
    _disposeControllers();
    _initializePlayer();
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 44, color: Colors.redAccent),
              const SizedBox(height: 10),
              const Text(
                'Stream indisponível',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const SizedBox(height: 6),
              Text(
                _errorMessage ?? 'Não foi possível reproduzir este canal no momento.',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _retry,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Tentar novamente'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (!_isInitialized || _chewieController == null) {
      return Stack(
        alignment: Alignment.center,
        children: [
          Container(color: Colors.black),
          const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text('Carregando stream...', style: TextStyle(color: Colors.white70, fontSize: 13)),
            ],
          ),
        ],
      );
    }

    return Stack(
      children: [
        Center(
          child: FittedBox(
            fit: widget.aspectRatioMode.fit,
            child: SizedBox(
              width: _videoController!.value.size.width > 0 ? _videoController!.value.size.width : 1280,
              height: _videoController!.value.size.height > 0 ? _videoController!.value.size.height : 720,
              child: Chewie(controller: _chewieController!),
            ),
          ),
        ),
        if (_isBuffering)
          Container(
            color: Colors.black45,
            child: const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 8),
                  Text('Bufferizando...', style: TextStyle(color: Colors.white70, fontSize: 12)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
