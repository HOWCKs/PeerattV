import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import '../models/stream.dart';

class VideoPlayerWidget extends StatefulWidget {
  final ChannelStream stream;
  final Function(String)? onError;

  const VideoPlayerWidget({super.key, required this.stream, this.onError});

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

  @override
  void initState() {
    super.initState();
    _initializePlayer();
  }

  @override
  void didUpdateWidget(covariant VideoPlayerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stream.url != widget.stream.url) {
      _disposeControllers();
      _initializePlayer();
    }
  }

  @override
  void dispose() {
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
      if (widget.stream.referrer != null && widget.stream.referrer!.isNotEmpty) {
        headers['Referer'] = widget.stream.referrer!;
        headers['Referrer'] = widget.stream.referrer!;
      }
      if (widget.stream.userAgent != null && widget.stream.userAgent!.isNotEmpty) {
        headers['User-Agent'] = widget.stream.userAgent!;
      }

      final controller = headers.isNotEmpty
          ? VideoPlayerController.networkUrl(uri, httpHeaders: headers)
          : VideoPlayerController.networkUrl(uri);

      _videoController = controller;

      // Add listener for buffering and errors
      _videoController!.addListener(() {
        final value = _videoController!.value;
        if (value.hasError) {
          final error = value.errorDescription ?? 'Erro desconhecido no player';
          if (!_hasError) {
            setState(() {
              _hasError = true;
              _errorMessage = error;
              _isBuffering = false;
            });
            widget.onError?.call(error);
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

      // Check if video has valid size
      if (_videoController!.value.duration == Duration.zero) {
        // Some HLS streams may have zero duration initially, still allow playback
      }

      _chewieController = ChewieController(
        videoPlayerController: _videoController!,
        autoPlay: true,
        looping: false,
        allowFullScreen: true,
        allowMuting: true,
        showControls: true,
        materialProgressColors: ChewieProgressColors(
          playedColor: Colors.deepPurpleAccent,
          handleColor: Colors.deepPurpleAccent,
          backgroundColor: Colors.white24,
          bufferedColor: Colors.white38,
        ),
        placeholder: Container(
          color: Colors.black,
          child: const Center(child: CircularProgressIndicator()),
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

      setState(() {
        _isInitialized = true;
        _isBuffering = false;
      });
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
              const Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
              const SizedBox(height: 12),
              const Text('Stream indisponível', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(
                _errorMessage ?? 'Não foi possível reproduzir este canal. O stream pode estar offline, bloqueado geograficamente ou com formato incompatível.',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'URL: ${widget.stream.url}',
                style: const TextStyle(color: Colors.white38, fontSize: 10),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton.icon(
                    onPressed: _retry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Tentar novamente'),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.deepPurple, foregroundColor: Colors.white),
                  ),
                ],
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
        Chewie(controller: _chewieController!),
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
