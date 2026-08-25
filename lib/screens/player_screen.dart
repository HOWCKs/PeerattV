import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/enriched_channel.dart';
import '../models/stream.dart';

class PlayerScreen extends StatelessWidget {
  final EnrichedChannel enrichedChannel;

  const PlayerScreen({super.key, required this.enrichedChannel});

  @override
  Widget build(BuildContext context) {
    final bestStream = enrichedChannel.bestStream;
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E1E1E),
        title: Text(enrichedChannel.channel.name, overflow: TextOverflow.ellipsis),
      ),
      body: Column(
        children: [
          // Player placeholder - will be implemented in Etapa 5 with video_player
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Container(
              color: Colors.black,
              child: bestStream != null
                  ? _buildStreamPlaceholder(context, bestStream)
                  : const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
                          SizedBox(height: 12),
                          Text('Nenhum stream disponível', style: TextStyle(color: Colors.white70)),
                        ],
                      ),
                    ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (enrichedChannel.logoUrl != null)
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: Colors.white10,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: CachedNetworkImage(
                            imageUrl: enrichedChannel.logoUrl!,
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
                              enrichedChannel.channel.name,
                              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${enrichedChannel.channel.country} • ${enrichedChannel.channel.categories.join(', ')}',
                              style: const TextStyle(color: Colors.white70, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Divider(color: Colors.white12),
                  const SizedBox(height: 16),
                  Text('Streams disponíveis (${enrichedChannel.streams.length})', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  ...enrichedChannel.streams.map((s) => _buildStreamTile(context, s, isBest: s == bestStream)),
                  const SizedBox(height: 16),
                  if (enrichedChannel.channel.website != null)
                    ListTile(
                      leading: const Icon(Icons.language, color: Colors.white54),
                      title: const Text('Website', style: TextStyle(color: Colors.white70)),
                      subtitle: Text(enrichedChannel.channel.website!, style: const TextStyle(color: Colors.white54)),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStreamPlaceholder(BuildContext context, ChannelStream stream) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.play_circle_fill, size: 64, color: Colors.white70),
            const SizedBox(height: 12),
            Text(
              'Player HLS será implementado na Etapa 5',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.white70),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              stream.url,
              style: const TextStyle(color: Colors.white38, fontSize: 11),
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 16),
            if (stream.isHls)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: Colors.green.withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
                child: const Text('HLS • m3u8', style: TextStyle(color: Colors.greenAccent, fontSize: 12)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStreamTile(BuildContext context, ChannelStream stream, {bool isBest = false}) {
    return Card(
      color: isBest ? const Color(0xFF2A2A4A) : const Color(0xFF1E1E1E),
      child: ListTile(
        leading: Icon(stream.isHls ? Icons.hd : Icons.play_arrow, color: isBest ? Colors.deepPurpleAccent : Colors.white54),
        title: Text(stream.title, style: TextStyle(color: isBest ? Colors.white : Colors.white70, fontWeight: isBest ? FontWeight.bold : FontWeight.normal)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(stream.url, style: const TextStyle(color: Colors.white38, fontSize: 11), maxLines: 2, overflow: TextOverflow.ellipsis),
            if (stream.quality != null) Text('Qualidade: ${stream.quality}', style: const TextStyle(color: Colors.white54, fontSize: 11)),
          ],
        ),
        trailing: isBest ? const Icon(Icons.star, color: Colors.amber) : null,
      ),
    );
  }
}
