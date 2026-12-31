import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/enriched_channel.dart';
import '../providers/epg_provider.dart';
import '../utils/category_helper.dart';
import '../utils/country_helper.dart';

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
    final countryName = CountryHelper.getCountryName(channel.country);

    return Card(
      color: const Color(0xFF1E1E1E),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Colors.white10),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            children: [
              // Logo
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: Colors.white10,
                  borderRadius: BorderRadius.circular(10),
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

              // Info & EPG
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Name and country badge
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            channel.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.white10,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.flag_outlined,
                                size: 11,
                                color: Colors.white70,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                countryName,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),

                    // Categories and Stream Status
                    Row(
                      children: [
                        if (channel.categories.isNotEmpty) ...[
                          _buildCategoryBadge(channel.categories.first),
                          const SizedBox(width: 6),
                        ],
                        Icon(
                          hasHls ? Icons.hd : (hasStream ? Icons.play_circle_outline : Icons.error_outline),
                          size: 13,
                          color: hasHls ? Colors.greenAccent : (hasStream ? Colors.orangeAccent : Colors.redAccent),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          hasHls ? 'HLS' : (hasStream ? 'Stream' : 'Sem stream'),
                          style: TextStyle(
                            color: hasHls ? Colors.greenAccent : (hasStream ? Colors.orangeAccent : Colors.redAccent),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),

                    // EPG Live Program Snippet
                    Consumer<EpgProvider>(
                      builder: (context, epg, _) {
                        final liveProg = epg.getLiveProgram(channel.id);
                        if (liveProg == null) return const SizedBox.shrink();

                        return Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Row(
                            children: [
                              const Icon(Icons.circle, color: Colors.redAccent, size: 6),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  'Ao vivo: ${liveProg.title} (${liveProg.remainingFormatted})',
                                  style: const TextStyle(color: Colors.white60, fontSize: 11),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),

              // Favorite & Arrow
              if (onFavoriteToggle != null)
                IconButton(
                  icon: Icon(
                    isFavorite ? Icons.favorite : Icons.favorite_border,
                    color: isFavorite ? Colors.redAccent : Colors.white38,
                    size: 22,
                  ),
                  onPressed: onFavoriteToggle,
                ),
              const Icon(Icons.chevron_right, color: Colors.white24, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryBadge(String cat) {
    final info = CategoryHelper.getInfo(cat);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: info.color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(info.icon, size: 10, color: info.color),
          const SizedBox(width: 4),
          Text(
            info.label,
            style: TextStyle(color: info.color, fontSize: 10, fontWeight: FontWeight.bold),
          ),
        ],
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
    final countryCode = CountryHelper.getCountryCode(enrichedChannel.channel.country);

    return Card(
      color: const Color(0xFF1E1E1E),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Colors.white10),
      ),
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
                              placeholder: (c, u) => const Center(
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                ),
                              ),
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
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.flag_outlined,
                            size: 11,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            countryCode,
                            style: const TextStyle(color: Colors.white, fontSize: 10),
                          ),
                        ],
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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    if (enrichedChannel.channel.categories.isNotEmpty)
                      Text(
                        CategoryHelper.getLabel(enrichedChannel.channel.categories.first),
                        style: const TextStyle(color: Colors.white54, fontSize: 10),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    const Spacer(),
                    Row(
                      children: [
                        Icon(
                          enrichedChannel.hasHlsStream ? Icons.hd : Icons.play_circle_outline,
                          size: 12,
                          color: enrichedChannel.hasHlsStream ? Colors.greenAccent : Colors.orangeAccent,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          enrichedChannel.hasHlsStream ? 'HLS' : 'Stream',
                          style: TextStyle(
                            color: enrichedChannel.hasHlsStream ? Colors.greenAccent : Colors.orangeAccent,
                            fontSize: 10,
                          ),
                        ),
                      ],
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
