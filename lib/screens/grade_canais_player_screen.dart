import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/rede_canais_channel.dart';
import '../models/stream.dart';
import '../providers/favorites_provider.dart';
import '../services/navigation_feedback.dart';
import '../services/rede_canais_player_url.dart';
import '../services/rede_canais_service.dart';
import '../theme/app_theme.dart';
import '../widgets/grade_canais_widgets.dart';
import '../widgets/loading_view.dart';
import '../widgets/rede_canais_web_view.dart';
import 'video_player_widget.dart';


class GradeCanaisPlayerScreen extends StatefulWidget {
  final RedeCanaisChannel channel;
  final List<RedeCanaisChannel> channels;
  final RedeCanaisService? service;

  const GradeCanaisPlayerScreen({
    super.key,
    required this.channel,
    this.channels = const [],
    this.service,
  });

  @override
  State<GradeCanaisPlayerScreen> createState() =>
      _GradeCanaisPlayerScreenState();
}

class _GradeCanaisPlayerScreenState extends State<GradeCanaisPlayerScreen> {
  late final RedeCanaisService _service;
  late final bool _ownsService;
  late RedeCanaisChannel _currentChannel;
  late List<RedeCanaisChannel> _channels;
  ChannelStream? _stream;
  String? _errorMessage;
  bool _isLoading = true;
  bool _showOfficialPlayer = false;
  bool _isFullscreen = false;
  int _loadRequest = 0;
  int _officialPlayerAttempt = 0;

  @override
  void initState() {
    super.initState();
    _currentChannel = widget.channel;
    _channels = widget.channels.isEmpty
        ? [widget.channel]
        : List<RedeCanaisChannel>.of(widget.channels);
    if (!_channels.any((channel) => channel.id == _currentChannel.id)) {
      _channels.insert(0, _currentChannel);
    }
    _ownsService = widget.service == null;
    _service = widget.service ?? RedeCanaisService();
    _loadStream();
  }

  @override
  void didUpdateWidget(covariant GradeCanaisPlayerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.channel.id != widget.channel.id) {
      _currentChannel = widget.channel;
      _loadStream();
    }
  }

  @override
  void dispose() {
    _loadRequest++;
    if (_isFullscreen) {
      unawaited(_restoreSystemUi());
    }
    if (_ownsService) _service.dispose();
    super.dispose();
  }

  Future<void> _loadStream() async {
    final request = ++_loadRequest;
    final channel = _currentChannel;
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
        _stream = null;
        _showOfficialPlayer = false;
      });
    }

    try {
      final stream = await _service.fetchStream(channel);
      if (!mounted || request != _loadRequest) return;
      if (stream == null) {
        setState(() {
          _showOfficialPlayer = true;
          _isLoading = false;
          _errorMessage =
              'Sem HLS autorizado disponível. Abrindo o player oficial do RedeCanais dentro do app.';
        });
        return;
      }
      setState(() {
        _stream = stream;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted || request != _loadRequest) return;
      setState(() {
        _showOfficialPlayer = true;
        _isLoading = false;
        _errorMessage =
            'HLS indisponível. Abrindo o player oficial do RedeCanais dentro do app.';
      });
    }
  }

  void _useOfficialPlayer(String message) {
    if (!mounted || _showOfficialPlayer) return;
    setState(() {
      _stream = null;
      _showOfficialPlayer = true;
      _isLoading = false;
      _errorMessage = message;
      _officialPlayerAttempt++;
    });
  }

  void _selectChannel(RedeCanaisChannel channel) {
    if (channel.id == _currentChannel.id) return;
    setState(() => _currentChannel = channel);
    _loadStream();
  }

  RedeCanaisChannel? get _nextChannel {
    final index = _channels.indexWhere((channel) => channel.id == _currentChannel.id);
    if (index < 0 || index + 1 >= _channels.length) return null;
    return _channels[index + 1];
  }

  RedeCanaisChannel? get _previousChannel {
    final index = _channels.indexWhere((channel) => channel.id == _currentChannel.id);
    if (index <= 0) return null;
    return _channels[index - 1];
  }

  void _selectRelativeChannel(RedeCanaisChannel? channel) {
    if (channel == null) return;
    NavigationFeedback.click();
    _selectChannel(channel);
  }

  Future<void> _toggleFullscreen() async {
    NavigationFeedback.click();
    final nextValue = !_isFullscreen;
    setState(() => _isFullscreen = nextValue);
    try {
      if (nextValue) {
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
        await SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
      } else {
        await _restoreSystemUi();
      }
    } catch (_) {
      // The custom fullscreen layout still works when system UI is unavailable.
    }
  }

  Future<void> _restoreSystemUi() async {
    try {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: _isFullscreen
          ? null
          : AppBar(
              backgroundColor: AppColors.surface,
              title: Text(_currentChannel.name, overflow: TextOverflow.ellipsis),
              actions: [
                Consumer<FavoritesProvider>(
                  builder: (context, favorites, _) {
                    final favorite = favorites.isFavorite(_currentChannel.id);
                    return IconButton(
                      tooltip: favorite ? 'Remover dos favoritos' : 'Favoritar canal',
                      icon: Icon(
                        favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        color: favorite ? Colors.pinkAccent : Colors.white,
                      ),
                      onPressed: () {
                        NavigationFeedback.click();
                        favorites.toggleFavorite(_currentChannel.id);
                      },
                    );
                  },
                ),
                IconButton(
                  tooltip: 'Tela cheia com lista de canais',
                  icon: const Icon(Icons.fullscreen_rounded),
                  onPressed: _toggleFullscreen,
                ),
                IconButton(
                  tooltip: 'Tentar reproduzir novamente',
                  icon: const Icon(Icons.refresh_rounded),
                  onPressed: _isLoading ? null : _loadStream,
                ),
              ],
            ),
      body: _isFullscreen ? _buildFullscreen() : _buildNormal(),
    );
  }

  Widget _buildNormal() {
    return Column(
      children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: _buildVideo(),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GradeCanaisLogo(channel: _currentChannel, size: 58),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _currentChannel.name,
                            style: const TextStyle(
                              color: AppColors.text,
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _currentChannel.number != null
                                ? 'Canal ${_currentChannel.number}'
                                : gradeCanaisCategoryLabel(_currentChannel.category),
                            style: const TextStyle(color: AppColors.muted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_errorMessage != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.orange.withOpacity(0.3)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info_outline, color: Colors.orangeAccent, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(color: Colors.orangeAccent, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _previousChannel == null
                          ? null
                          : () => _selectRelativeChannel(_previousChannel),
                      icon: const Icon(Icons.skip_previous_rounded),
                      label: const Text('Anterior'),
                      style: _playerButtonStyle(),
                    ),
                    OutlinedButton.icon(
                      onPressed: _nextChannel == null
                          ? null
                          : () => _selectRelativeChannel(_nextChannel),
                      icon: const Icon(Icons.skip_next_rounded),
                      label: const Text('Próximo canal'),
                      style: _playerButtonStyle(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'A reprodução acontece dentro do PeerattV. Usamos somente HLS com URL autorizada; sem ela, abrimos o player oficial do RedeCanais em WebView. A fonte pode limitar a embed.',
                  style: TextStyle(color: AppColors.muted, fontSize: 12, height: 1.5),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  ButtonStyle _playerButtonStyle() => OutlinedButton.styleFrom(
        foregroundColor: AppColors.text,
        side: const BorderSide(color: Colors.white24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      );

  Widget _buildFullscreen() {
    return SafeArea(
      child: Column(
        children: [
          Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            color: AppColors.surface,
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Sair da tela cheia',
                  icon: const Icon(Icons.fullscreen_exit_rounded),
                  onPressed: _toggleFullscreen,
                ),
                Expanded(
                  child: Text(
                    _currentChannel.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w600),
                  ),
                ),
                Consumer<FavoritesProvider>(
                  builder: (context, favorites, _) {
                    final favorite = favorites.isFavorite(_currentChannel.id);
                    return IconButton(
                      tooltip: favorite ? 'Remover dos favoritos' : 'Favoritar canal',
                      icon: Icon(
                        favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        color: favorite ? Colors.pinkAccent : Colors.white,
                      ),
                      onPressed: () {
                        NavigationFeedback.click();
                        favorites.toggleFavorite(_currentChannel.id);
                      },
                    );
                  },
                ),
                IconButton(
                  tooltip: 'Canal anterior',
                  icon: const Icon(Icons.skip_previous_rounded),
                  onPressed: _previousChannel == null
                      ? null
                      : () => _selectRelativeChannel(_previousChannel),
                ),
                IconButton(
                  tooltip: 'Próximo canal',
                  icon: const Icon(Icons.skip_next_rounded),
                  onPressed: _nextChannel == null
                      ? null
                      : () => _selectRelativeChannel(_nextChannel),
                ),
              ],
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final sidebarWidth = constraints.maxWidth >= 700 ? 310.0 : 240.0;
                return Row(
                  children: [
                    Expanded(child: _buildVideo()),
                    SizedBox(
                      width: sidebarWidth,
                      child: GradeCanaisChannelSidebar(
                        channels: _channels,
                        currentChannelId: _currentChannel.id,
                        onSelected: _selectChannel,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVideo() {
    if (_isLoading) {
      return Container(
        color: Colors.black,
        child: const LoadingView(
          message: 'Verificando HLS autorizado...',
          variant: LoadingViewVariant.inline,
        ),
      );
    }

    final stream = _stream;
    if (_showOfficialPlayer || stream == null) {
      return _buildOfficialPlayer();
    }

    return VideoPlayerWidget(
      stream: stream,
      allowFullScreen: false,
      onError: (_) => _useOfficialPlayer(
        'Não foi possível reproduzir o HLS autorizado. Abrindo o player oficial do RedeCanais.',
      ),
    );
  }

  Widget _buildOfficialPlayer() {
    final playerUrl = RedeCanaisPlayerUrl.forChannel(_currentChannel);
    if (playerUrl == null) {
      return Container(
        color: Colors.black,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.live_tv_outlined,
                  size: 46,
                  color: AppColors.primaryLight,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Player oficial indisponível',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  _errorMessage ??
                      'Não há uma URL oficial válida para este canal.',
                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _loadStream,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Tentar novamente'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return RedeCanaisWebView(
      key: ValueKey('${_currentChannel.id}-$_officialPlayerAttempt'),
      url: playerUrl.toString(),
      onError: (message) {
        if (mounted) setState(() => _errorMessage = message);
      },
    );
  }
}
