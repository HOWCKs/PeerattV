import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../models/enriched_channel.dart';

class ChannelCard extends StatelessWidget {
  final EnrichedChannel enrichedChannel;
  final VoidCallback onTap;
  final VoidCallback? onFavoriteToggle;
  final bool isFavorite;

  const ChannelCard({
    super.key,
    required this.enrichedChannel,
    required this.onTap,
    this.onFavoriteToggle,
    this.isFavorite = false,
  });

  @override
  Widget build(BuildContext context) {
    final channel = enrichedChannel.channel;
    final hasStream = enrichedChannel.hasStream;
    final hasHls = enrichedChannel.hasHlsStream;

    return Card(
      color: const Color(0xFF1E1E1E),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            children: [
              // Logo
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: Colors.white10,
                  borderRadius: BorderRadius.circular(8),
                ),
                clipBehavior: Clip.antiAlias,
                child: enrichedChannel.logoUrl != null
                    ? CachedNetworkImage(
                        imageUrl: enrichedChannel.logoUrl!,
                        fit: BoxFit.contain,
                        placeholder: (context, url) => const Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                        errorWidget: (context, url, error) => const Icon(Icons.tv, color: Colors.white38),
                      )
                    : const Icon(Icons.tv, color: Colors.white38),
              ),
              const SizedBox(width: 12),
              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      channel.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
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
                            channel.country,
                            style: const TextStyle(color: Colors.white70, fontSize: 11),
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (channel.categories.isNotEmpty)
                          Expanded(
                            child: Text(
                              channel.categories.take(2).join(', '),
                              style: const TextStyle(color: Colors.white54, fontSize: 11),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          hasHls ? Icons.hd : (hasStream ? Icons.play_circle_outline : Icons.error_outline),
                          size: 14,
                          color: hasHls ? Colors.greenAccent : (hasStream ? Colors.orangeAccent : Colors.redAccent),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          hasHls ? 'HLS disponível' : (hasStream ? 'Stream disponível' : 'Sem stream'),
                          style: TextStyle(
                            color: hasHls ? Colors.greenAccent : (hasStream ? Colors.orangeAccent : Colors.redAccent),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Favorite
              if (onFavoriteToggle != null)
                IconButton(
                  icon: Icon(
                    isFavorite ? Icons.favorite : Icons.favorite_border,
                    color: isFavorite ? Colors.redAccent : Colors.white54,
                  ),
                  onPressed: onFavoriteToggle,
                ),
              const Icon(Icons.chevron_right, color: Colors.white24),
            ],
          ),
        ),
      ),
    );
  }
}

class ChannelGridCard extends StatelessWidget {
  final EnrichedChannel enrichedChannel;
  final VoidCallback onTap;
  final VoidCallback? onFavoriteToggle;
  final bool isFavorite;

  const ChannelGridCard({
    super.key,
    required this.enrichedChannel,
    required this.onTap,
    this.onFavoriteToggle,
    this.isFavorite = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFF1E1E1E),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 3,
              child: Stack(
                children: [
                  Container(
                    decoration: const BoxDecoration(
                      color: Colors.white10,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Center(
                      child: enrichedChannel.logoUrl != null
                          ? CachedNetworkImage(
                              imageUrl: enrichedChannel.logoUrl!,
                              fit: BoxFit.contain,
                              placeholder: (c, u) => const CircularProgressIndicator(strokeWidth: 2),
                              errorWidget: (c, u, e) => const Icon(Icons.tv, size: 40, color: Colors.white38),
                            )
                          : const Icon(Icons.tv, size: 40, color: Colors.white38),
                    ),
                  ),
                  if (onFavoriteToggle != null)
                    Positioned(
                      top: 4,
                      right: 4,
                      child: InkWell(
                        onTap: onFavoriteToggle,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(
                            color: Colors.black54,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isFavorite ? Icons.favorite : Icons.favorite_border,
                            size: 18,
                            color: isFavorite ? Colors.redAccent : Colors.white,
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    bottom: 4,
                    left: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black87,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        enrichedChannel.channel.country,
                        style: const TextStyle(color: Colors.white, fontSize: 10),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      enrichedChannel.channel.name,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const Spacer(),
                    Text(
                      enrichedChannel.channel.categories.take(2).join(', '),
                      style: const TextStyle(color: Colors.white54, fontSize: 10),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
