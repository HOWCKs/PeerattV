import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:provider/provider.dart';
import '../models/enriched_channel.dart';
import '../models/stream.dart';
import '../providers/channel_provider.dart';
import '../providers/epg_provider.dart';
import '../providers/favorites_provider.dart';
import '../providers/recent_channels_provider.dart';
import '../utils/category_helper.dart';
import '../utils/haptics.dart';
import '../utils/country_helper.dart';
import '../widgets/epg_widget.dart';
import 'video_player_widget.dart';

class PlayerScreen extends StatefulWidget {
  final EnrichedChannel enrichedChannel;

  const PlayerScreen({super.key, required this.enrichedChannel});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late EnrichedChannel _currentChannel;
  ChannelStream? _selectedStream;
  int _currentStreamIndex = 0;
  bool _hasError = false;
  String? _errorMessage;
  PlayerAspectRatioMode _aspectRatioMode = PlayerAspectRatioMode.fit16x9;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    _currentChannel = widget.enrichedChannel;
    _initStream();
    _registerRecent();
  }

  void _initStream() {
    if (_currentChannel.streams.isNotEmpty) {
      final best = _currentChannel.bestStream;
      _selectedStream = best ?? _currentChannel.streams.first;
      _currentStreamIndex = _currentChannel.streams.indexOf(_selectedStream!);
      if (_currentStreamIndex < 0) _currentStreamIndex = 0;
    } else {
      _selectedStream = null;
      _currentStreamIndex = 0;
    }
    _hasError = false;
    _errorMessage = null;
  }

  void _registerRecent() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<RecentChannelsProvider>().addRecent(_currentChannel.channel.id);
        context.read<EpgProvider>().loadEpgForChannel(
              _currentChannel.channel.id,
              channelName: _currentChannel.channel.name,
              categories: _currentChannel.channel.categories,
            );
      }
    });
  }

  void _switchChannel(EnrichedChannel newChannel) {
    Haptics.channelTick();
    setState(() {
      _currentChannel = newChannel;
      _initStream();
    });
    _registerRecent();
  }

  void _cycleAspectRatio() {
    final modes = PlayerAspectRatioMode.values;
    final nextIndex = (_aspectRatioMode.index + 1) % modes.length;
    setState(() {
      _aspectRatioMode = modes[nextIndex];
    });

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.aspect_ratio, color: Colors.deepPurpleAccent, size: 20),
            const SizedBox(width: 8),
            Text('Proporção: ${_aspectRatioMode.label}'),
          ],
        ),
        duration: const Duration(seconds: 1),
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF2A2A2A),
      ),
    );
  }

  void _handlePlayerError(String error) {
    // If multiple streams available, attempt auto-fallback to next stream
    final streams = _currentChannel.streams;
    if (streams.length > 1 && _currentStreamIndex + 1 < streams.length) {
      final nextIndex = _currentStreamIndex + 1;
      final nextStream = streams[nextIndex];

      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Stream ${_currentStreamIndex + 1} falhou. Alternando para Stream ${nextIndex + 1}...',
          ),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.deepPurple,
        ),
      );

      setState(() {
        _currentStreamIndex = nextIndex;
        _selectedStream = nextStream;
        _hasError = false;
        _errorMessage = null;
      });
      return;
    }

    setState(() {
      _hasError = true;
      _errorMessage = error;
    });
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final channel = _currentChannel.channel;
    final bestStream = _currentChannel.bestStream;
    final countryFlag = CountryHelper.getCountryFlag(channel.country);
    final countryName = CountryHelper.getCountryName(channel.country);

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E1E1E),
        title: Text(channel.name, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: const Icon(Icons.aspect_ratio),
            onPressed: _cycleAspectRatio,
            tooltip: 'Alternar proporção de tela (${_aspectRatioMode.label})',
          ),
          Consumer<FavoritesProvider>(
            builder: (context, favProvider, _) {
              final isFav = favProvider.isFavorite(channel.id);
              return IconButton(
                icon: Icon(
                  isFav ? Icons.favorite : Icons.favorite_border,
                  color: isFav ? Colors.redAccent : Colors.white,
                ),
                onPressed: () => favProvider.toggleFavorite(channel.id),
                tooltip: isFav ? 'Remover dos favoritos' : 'Adicionar aos favoritos',
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Player area
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Container(
              color: Colors.black,
              child: _selectedStream != null && _selectedStream!.isValidUrl
                  ? _hasError
                      ? _buildErrorPlayer()
                      : VideoPlayerWidget(
                          stream: _selectedStream!,
                          aspectRatioMode: _aspectRatioMode,
                          isLive: true,
                          onError: _handlePlayerError,
                        )
                  : const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
                          SizedBox(height: 12),
                          Text('Nenhum stream disponível', style: TextStyle(color: Colors.white70)),
                          SizedBox(height: 8),
                          Text(
                            'Este canal não possui streams HLS públicos no momento.',
                            style: TextStyle(color: Colors.white38, fontSize: 12),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
            ),
          ),

          // Channel details, EPG, streams and recents
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Channel Header Info
                  Row(
                    children: [
                      if (_currentChannel.logoUrl != null)
                        Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            color: Colors.white10,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: CachedNetworkImage(
                            imageUrl: _currentChannel.logoUrl!,
                            fit: BoxFit.contain,
                            errorWidget: (c, u, e) => const Icon(Icons.tv, color: Colors.white38),
                          ),
                        ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              channel.name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.white10,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    '$countryFlag $countryName',
                                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                if (channel.categories.isNotEmpty)
                                  Expanded(
                                    child: Text(
                                      channel.categories.map(CategoryHelper.getLabel).join(', '),
                                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(
                                  _currentChannel.hasHlsStream ? Icons.check_circle : Icons.warning,
                                  size: 13,
                                  color: _currentChannel.hasHlsStream
                                      ? Colors.greenAccent
                                      : Colors.orangeAccent,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _currentChannel.hasHlsStream
                                      ? 'HLS disponível (${_currentChannel.streams.length} fontes)'
                                      : 'Verifique streams abaixo',
                                  style: TextStyle(
                                    color: _currentChannel.hasHlsStream
                                        ? Colors.greenAccent
                                        : Colors.orangeAccent,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // AUTOMATIC EPG CARD
                  EpgNowPlayingCard(enrichedChannel: _currentChannel),

                  const SizedBox(height: 16),

                  // RECENT CHANNELS MINI-CAROUSEL
                  _buildRecentChannelsSection(),

                  const SizedBox(height: 16),
                  const Divider(color: Colors.white12),
                  const SizedBox(height: 12),

                  // STREAMS LIST
                  Row(
                    children: [
                      Text(
                        'Fontes de Transmissão (${_currentChannel.streams.length})',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      const Spacer(),
                      if (_hasError)
                        TextButton.icon(
                          onPressed: () => setState(() {
                            _hasError = false;
                            _errorMessage = null;
                          }),
                          icon: const Icon(Icons.refresh, size: 16),
                          label: const Text('Tentar novamente'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  if (_hasError && _errorMessage != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.redAccent.withOpacity(0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline, color: Colors.redAccent, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),

                  ..._currentChannel.streams.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final s = entry.value;
                    return _buildStreamTile(
                      context,
                      s,
                      index: idx,
                      isSelected: s == _selectedStream,
                      isBest: s == bestStream,
                    );
                  }),

                  const SizedBox(height: 16),
                  const Divider(color: Colors.white12),
                  const SizedBox(height: 8),
                  _buildInfoSection(_currentChannel),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentChannelsSection() {
    return Consumer2<RecentChannelsProvider, ChannelProvider>(
      builder: (context, recentsProvider, channelProvider, _) {
        final recentIds = recentsProvider.recentIds
            .where((id) => id != _currentChannel.channel.id)
            .take(10)
            .toList();

        if (recentIds.isEmpty) return const SizedBox.shrink();

        final allChannelsMap = {for (final c in channelProvider.allChannels) c.channel.id: c};
        final recentChannels = recentIds
            .map((id) => allChannelsMap[id])
            .whereType<EnrichedChannel>()
            .toList();

        if (recentChannels.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.history, color: Colors.deepPurpleAccent, size: 16),
                SizedBox(width: 6),
                Text(
                  'Troca Rápida de Canal',
                  style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: recentChannels.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final ch = recentChannels[index];
                  final flag = CountryHelper.getCountryFlag(ch.channel.country);
                  return ActionChip(
                    avatar: ch.logoUrl != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: CachedNetworkImage(
                              imageUrl: ch.logoUrl!,
                              width: 20,
                              height: 20,
                              fit: BoxFit.contain,
                              errorWidget: (_, __, ___) => const Icon(Icons.tv, size: 16),
                            ),
                          )
                        : Text(flag, style: const TextStyle(fontSize: 14)),
                    label: Text(
                      ch.channel.name,
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),
                    backgroundColor: const Color(0xFF1E1E1E),
                    side: const BorderSide(color: Colors.white12),
                    onPressed: () => _switchChannel(ch),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildErrorPlayer() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
            const SizedBox(height: 12),
            const Text(
              'Stream indisponível',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage ?? 'Não foi possível reproduzir este stream. Tente selecionar outra fonte abaixo.',
              style: const TextStyle(color: Colors.white70, fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => setState(() {
                _hasError = false;
                _errorMessage = null;
              }),
              icon: const Icon(Icons.refresh),
              label: const Text('Tentar novamente'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStreamTile(
    BuildContext context,
    ChannelStream stream, {
    required int index,
    bool isSelected = false,
    bool isBest = false,
  }) {
    return Card(
      color: isSelected ? const Color(0xFF2A2A4A) : const Color(0xFF1E1E1E),
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: isSelected ? Colors.deepPurpleAccent : Colors.white10,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: ListTile(
        dense: true,
        onTap: () {
          setState(() {
            _selectedStream = stream;
            _currentStreamIndex = index;
            _hasError = false;
            _errorMessage = null;
          });
        },
        leading: Icon(
          stream.isHls ? Icons.hd : Icons.play_arrow,
          color: isSelected ? Colors.deepPurpleAccent : Colors.white54,
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                'Fonte ${index + 1}: ${stream.title}',
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.white70,
                  fontWeight: isBest ? FontWeight.bold : FontWeight.normal,
                  fontSize: 13,
                ),
              ),
            ),
            if (isBest)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text('Melhor', style: TextStyle(color: Colors.amber, fontSize: 10)),
              ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              stream.url,
              style: const TextStyle(color: Colors.white38, fontSize: 10),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (stream.quality != null)
              Text(
                'Qualidade: ${stream.quality}',
                style: const TextStyle(color: Colors.white54, fontSize: 10),
              ),
          ],
        ),
        trailing: isSelected
            ? const Icon(Icons.play_circle_fill, color: Colors.deepPurpleAccent, size: 24)
            : const Icon(Icons.play_circle_outline, color: Colors.white24, size: 24),
      ),
    );
  }

  Widget _buildInfoSection(EnrichedChannel enriched) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Informações do Canal',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
        ),
        const SizedBox(height: 8),
        if (enriched.channel.website != null)
          ListTile(
            dense: true,
            leading: const Icon(Icons.language, color: Colors.white54, size: 20),
            title: const Text('Website', style: TextStyle(color: Colors.white70, fontSize: 13)),
            subtitle: Text(enriched.channel.website!, style: const TextStyle(color: Colors.white54, fontSize: 11)),
          ),
        ListTile(
          dense: true,
          leading: const Icon(Icons.info_outline, color: Colors.white54, size: 20),
          title: const Text('Identificador (ID)', style: TextStyle(color: Colors.white70, fontSize: 13)),
          subtitle: Text(enriched.channel.id, style: const TextStyle(color: Colors.white54, fontSize: 11)),
        ),
        if (enriched.channel.languages.isNotEmpty)
          ListTile(
            dense: true,
            leading: const Icon(Icons.translate, color: Colors.white54, size: 20),
            title: const Text('Idiomas', style: TextStyle(color: Colors.white70, fontSize: 13)),
            subtitle: Text(
              enriched.channel.languages.join(', '),
              style: const TextStyle(color: Colors.white54, fontSize: 11),
            ),
          ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white10,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Text(
            'Aviso: Este aplicativo utiliza apenas streams públicos disponibilizados pela comunidade iptv-org. A responsabilidade pela verificação de direitos autorais e licenças cabe ao usuário/operador.',
            style: TextStyle(color: Colors.white54, fontSize: 11),
          ),
        ),
      ],
    );
  }
}
