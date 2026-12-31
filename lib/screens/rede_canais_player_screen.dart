import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/rede_canais_channel.dart';
import '../models/stream.dart';
import '../services/rede_canais_service.dart';
import '../widgets/loading_view.dart';
import 'video_player_widget.dart';

class RedeCanaisPlayerScreen extends StatefulWidget {
  final RedeCanaisChannel channel;
  final RedeCanaisService? service;

  const RedeCanaisPlayerScreen({
    super.key,
    required this.channel,
    this.service,
  });

  @override
  State<RedeCanaisPlayerScreen> createState() => _RedeCanaisPlayerScreenState();
}

class _RedeCanaisPlayerScreenState extends State<RedeCanaisPlayerScreen> {
  late final RedeCanaisService _service;
  late final bool _ownsService;
  ChannelStream? _stream;
  String? _errorMessage;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _ownsService = widget.service == null;
    _service = widget.service ?? RedeCanaisService();
    _loadStream();
  }

  @override
  void dispose() {
    if (_ownsService) _service.dispose();
    super.dispose();
  }

  Future<void> _loadStream() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
        _stream = null;
      });
    }

    try {
      final stream = await _service.fetchStream(widget.channel);
      if (!mounted) return;
      setState(() {
        _stream = stream;
        _isLoading = false;
        if (stream == null) {
          _errorMessage = 'O site não expôs um stream compatível com o player nativo. '
              'Você pode abrir o player original do RedeCanais.';
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Não foi possível carregar o player: $error';
      });
    }
  }

  Future<void> _openOriginalPlayer() async {
    final uri = Uri.parse(widget.channel.pageUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível abrir o player original.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E1E1E),
        title: Text(widget.channel.name, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Tentar carregar o stream novamente',
            onPressed: _isLoading ? null : _loadStream,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const LoadingView(message: 'Procurando o player do canal...');
    }

    final stream = _stream;
    if (stream != null) {
      return Column(
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Container(
              color: Colors.black,
              child: VideoPlayerWidget(
                stream: stream,
                onError: (error) {
                  if (mounted) {
                    setState(() => _errorMessage = error);
                  }
                },
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.channel.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Fonte: ${stream.title}',
                    style: const TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _errorMessage!,
                      style: const TextStyle(color: Colors.orangeAccent, fontSize: 12),
                    ),
                  ],
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _openOriginalPlayer,
                    icon: const Icon(Icons.language),
                    label: const Text('Abrir player original do site'),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Se o stream falhar, o site pode estar usando um player protegido. '
                    'Neste caso, use o player original.',
                    style: TextStyle(color: Colors.white38, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.live_tv, size: 56, color: Colors.tealAccent),
            const SizedBox(height: 16),
            const Text(
              'Player nativo indisponível',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              _errorMessage ?? 'Não foi possível obter o stream deste canal.',
              style: const TextStyle(color: Colors.white60, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _openOriginalPlayer,
              icon: const Icon(Icons.language),
              label: const Text('Abrir player original'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.teal,
                foregroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _loadStream,
              icon: const Icon(Icons.refresh),
              label: const Text('Tentar novamente'),
            ),
          ],
        ),
      ),
    );
  }
}
