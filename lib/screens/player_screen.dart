import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:provider/provider.dart';
import '../models/enriched_channel.dart';
import '../models/stream.dart';
import '../providers/favorites_provider.dart';
import '../widgets/error_view.dart';
import 'video_player_widget.dart';

class PlayerScreen extends StatefulWidget {
  final EnrichedChannel enrichedChannel;

  const PlayerScreen({super.key, required this.enrichedChannel});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  ChannelStream? _selectedStream;
  bool _hasError = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _selectedStream = widget.enrichedChannel.bestStream ?? (widget.enrichedChannel.streams.isNotEmpty ? widget.enrichedChannel.streams.first : null);
  }

  @override
  Widget build(BuildContext context) {
    final enriched = widget.enrichedChannel;
    final bestStream = enriched.bestStream;

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E1E1E),
        title: Text(enriched.channel.name, overflow: TextOverflow.ellipsis),
        actions: [
          Consumer<FavoritesProvider>(
            builder: (context, favProvider, _) {
              final isFav = favProvider.isFavorite(enriched.channel.id);
              return IconButton(
                icon: Icon(isFav ? Icons.favorite : Icons.favorite_border, color: isFav ? Colors.redAccent : Colors.white),
                onPressed: () => favProvider.toggleFavorite(enriched.channel.id),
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
                          onError: (msg) {
                            setState(() {
                              _hasError = true;
                              _errorMessage = msg;
                            });
                          },
                        )
                  : const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
                          SizedBox(height: 12),
                          Text('Nenhum stream disponível', style: TextStyle(color: Colors.white70)),
                          SizedBox(height: 8),
                          Text('Este canal não possui streams HLS públicos no momento.',
                              style: TextStyle(color: Colors.white38, fontSize: 12), textAlign: TextAlign.center),
                        ],
                      ),
                    ),
            ),
          ),
          // Info and streams
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (enriched.logoUrl != null)
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: Colors.white10,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: CachedNetworkImage(
                            imageUrl: enriched.logoUrl!,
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
                              enriched.channel.name,
                              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(4)),
                                  child: Text(enriched.channel.country, style: const TextStyle(color: Colors.white70, fontSize: 11)),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    enriched.channel.categories.join(', '),
                                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(enriched.hasHlsStream ? Icons.check_circle : Icons.warning, size: 14, color: enriched.hasHlsStream ? Colors.greenAccent : Colors.orangeAccent),
                                const SizedBox(width: 4),
                                Text(enriched.hasHlsStream ? 'HLS disponível' : 'Verifique streams abaixo',
                                    style: TextStyle(color: enriched.hasHlsStream ? Colors.greenAccent : Colors.orangeAccent, fontSize: 11)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Divider(color: Colors.white12),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Text('Streams disponíveis (${enriched.streams.length})', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
                      decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.redAccent.withOpacity(0.3))),
                      child: Row(
                        children: [
                          const Icon(Icons.error, color: Colors.redAccent, size: 20),
                          const SizedBox(width: 8),
                          Expanded(child: Text(_errorMessage!, style: const TextStyle(color: Colors.redAccent, fontSize: 12))),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  ...enriched.streams.map((s) => _buildStreamTile(context, s, isSelected: s == _selectedStream, isBest: s == bestStream)),
                  const SizedBox(height: 16),
                  const Divider(color: Colors.white12),
                  const SizedBox(height: 8),
                  _buildInfoSection(enriched),
                ],
              ),
            ),
          ),
        ],
      ),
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
            const Text('Stream indisponível', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(
              _errorMessage ?? 'Não foi possível reproduzir este stream. Tente outro stream abaixo ou verifique sua conexão.',
              style: const TextStyle(color: Colors.white70, fontSize: 13),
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
              style: ElevatedButton.styleFrom(backgroundColor: Colors.deepPurple, foregroundColor: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStreamTile(BuildContext context, ChannelStream stream, {bool isSelected = false, bool isBest = false}) {
    return Card(
      color: isSelected ? const Color(0xFF2A2A4A) : const Color(0xFF1E1E1E),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: isSelected ? Colors.deepPurpleAccent : Colors.transparent, width: isSelected ? 1 : 0),
      ),
      child: ListTile(
        onTap: () {
          setState(() {
            _selectedStream = stream;
            _hasError = false;
            _errorMessage = null;
          });
        },
        leading: Icon(stream.isHls ? Icons.hd : Icons.play_arrow, color: isSelected ? Colors.deepPurpleAccent : Colors.white54),
        title: Row(
          children: [
            Expanded(child: Text(stream.title, style: TextStyle(color: isSelected ? Colors.white : Colors.white70, fontWeight: isBest ? FontWeight.bold : FontWeight.normal))),
            if (isBest)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: Colors.amber.withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
                child: const Text('Melhor', style: TextStyle(color: Colors.amber, fontSize: 10)),
              ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(stream.url, style: const TextStyle(color: Colors.white38, fontSize: 11), maxLines: 2, overflow: TextOverflow.ellipsis),
            if (stream.quality != null) Text('Qualidade: ${stream.quality}', style: const TextStyle(color: Colors.white54, fontSize: 11)),
          ],
        ),
        trailing: isSelected ? const Icon(Icons.play_circle_fill, color: Colors.deepPurpleAccent) : const Icon(Icons.play_circle_outline, color: Colors.white24),
      ),
    );
  }

  Widget _buildInfoSection(EnrichedChannel enriched) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Informações do canal', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (enriched.channel.website != null)
          ListTile(
            leading: const Icon(Icons.language, color: Colors.white54),
            title: const Text('Website', style: TextStyle(color: Colors.white70, fontSize: 14)),
            subtitle: Text(enriched.channel.website!, style: const TextStyle(color: Colors.white54, fontSize: 12)),
            dense: true,
          ),
        ListTile(
          leading: const Icon(Icons.info_outline, color: Colors.white54),
          title: const Text('ID do canal', style: TextStyle(color: Colors.white70, fontSize: 14)),
          subtitle: Text(enriched.channel.id, style: const TextStyle(color: Colors.white54, fontSize: 12)),
          dense: true,
        ),
        if (enriched.channel.languages.isNotEmpty)
          ListTile(
            leading: const Icon(Icons.translate, color: Colors.white54),
            title: const Text('Idiomas', style: TextStyle(color: Colors.white70, fontSize: 14)),
            subtitle: Text(enriched.channel.languages.join(', '), style: const TextStyle(color: Colors.white54, fontSize: 12)),
            dense: true,
          ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(8)),
          child: const Text(
            'Nota: Este aplicativo utiliza apenas streams públicos da API iptv-org. A responsabilidade pela verificação de licenças de conteúdo é do operador do aplicativo. Nem todos os canais estão liberados para redistribuição comercial.',
            style: TextStyle(color: Colors.white54, fontSize: 11),
          ),
        ),
      ],
    );
  }
}
