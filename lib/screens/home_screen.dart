import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/enriched_channel.dart';
import '../providers/channel_provider.dart';
import '../providers/epg_provider.dart';
import '../providers/favorites_provider.dart';
import '../providers/recent_channels_provider.dart';
import '../utils/country_helper.dart';
import '../utils/haptics.dart';
import '../widgets/channel_card.dart';
import '../widgets/error_view.dart';
import '../widgets/loading_view.dart';
import '../widgets/search_bar.dart';
import 'player_screen.dart';
import 'favorites_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isGrid = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ChannelProvider>().loadChannels().then((_) {
        _preloadEpg();
      });
    });
  }

  void _preloadEpg() {
    if (!mounted) return;
    final channels = context.read<ChannelProvider>().filteredChannels.take(15).toList();
    final names = {for (final c in channels) c.channel.id: c.channel.name};
    final cats = {for (final c in channels) c.channel.id: c.channel.categories};
    context.read<EpgProvider>().preloadBatch(
          channels.map((c) => c.channel.id).toList(),
          names: names,
          categories: cats,
        );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Row(
          children: [
            Icon(Icons.live_tv, color: Colors.deepPurpleAccent),
            SizedBox(width: 8),
            Text('TV ao Vivo • iptv-org', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(_isGrid ? Icons.view_list : Icons.grid_view),
            onPressed: () => setState(() => _isGrid = !_isGrid),
            tooltip: 'Alternar visualização',
          ),
          IconButton(
            icon: const Icon(Icons.favorite, color: Colors.redAccent),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const FavoritesScreen()),
              );
            },
            tooltip: 'Favoritos',
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => context.read<ChannelProvider>().loadChannels(forceRefresh: true),
            tooltip: 'Atualizar',
          ),
        ],
      ),
      body: Consumer3<ChannelProvider, FavoritesProvider, RecentChannelsProvider>(
        builder: (context, channelProvider, favoritesProvider, recentsProvider, child) {
          final state = channelProvider.state;

          return Column(
            children: [
              // Search and filters
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  children: [
                    ChannelSearchBar(
                      initialQuery: channelProvider.searchQuery,
                      onChanged: (q) {
                        channelProvider.setSearchQuery(q);
                        _preloadEpg();
                      },
                      onClear: () {
                        channelProvider.setSearchQuery('');
                        _preloadEpg();
                      },
                    ),
                    const SizedBox(height: 10),
                    FilterChips(
                      countries: channelProvider.availableCountries,
                      categories: channelProvider.availableCategories,
                      selectedCountry: channelProvider.selectedCountry,
                      selectedCategory: channelProvider.selectedCategory,
                      onlyHls: channelProvider.onlyHls,
                      onCountryChanged: (c) {
                        channelProvider.setCountry(c);
                        _preloadEpg();
                      },
                      onCategoryChanged: (cat) {
                        channelProvider.setCategory(cat);
                        _preloadEpg();
                      },
                      onOnlyHlsChanged: (v) {
                        channelProvider.setOnlyHls(v);
                        _preloadEpg();
                      },
                      onClearFilters: () {
                        channelProvider.clearFilters();
                        _preloadEpg();
                      },
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(
                          '${channelProvider.filteredChannels.length} canais encontrados',
                          style: const TextStyle(color: Colors.white54, fontSize: 12),
                        ),
                        const Spacer(),
                        if (channelProvider.lastUpdated != null)
                          Text(
                            'Atualizado: ${_formatDate(channelProvider.lastUpdated!)}',
                            style: const TextStyle(color: Colors.white30, fontSize: 10),
                          ),
                      ],
                    ),
                  ],
                ),
              ),

              // Recent Channels Row (if any)
              if (recentsProvider.hasRecents && channelProvider.searchQuery.isEmpty && channelProvider.selectedCountry == null && channelProvider.selectedCategory == null)
                _buildRecentsRow(channelProvider, recentsProvider),

              const Divider(height: 1, color: Colors.white12),

              // Main Channels Content
              Expanded(
                child: _buildContent(context, channelProvider, favoritesProvider, state),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildRecentsRow(ChannelProvider channelProvider, RecentChannelsProvider recentsProvider) {
    final allChannelsMap = {for (final c in channelProvider.allChannels) c.channel.id: c};
    final recentChannels = recentsProvider.recentIds
        .map((id) => allChannelsMap[id])
        .whereType<EnrichedChannel>()
        .take(10)
        .toList();

    if (recentChannels.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: const Color(0xFF161616),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.history, size: 14, color: Colors.deepPurpleAccent),
              const SizedBox(width: 4),
              const Text(
                'Assistidos Recentemente',
                style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              InkWell(
                onTap: () => recentsProvider.clearRecents(),
                child: const Text('Limpar', style: TextStyle(color: Colors.white38, fontSize: 11)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 42,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: recentChannels.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final enriched = recentChannels[index];
                final flag = CountryHelper.getCountryFlag(enriched.channel.country);

                return ActionChip(
                  avatar: enriched.logoUrl != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: CachedNetworkImage(
                            imageUrl: enriched.logoUrl!,
                            width: 18,
                            height: 18,
                            fit: BoxFit.contain,
                            errorWidget: (_, __, ___) => const Icon(Icons.tv, size: 14),
                          ),
                        )
                      : Text(flag, style: const TextStyle(fontSize: 12)),
                  label: Text(
                    enriched.channel.name,
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                  backgroundColor: const Color(0xFF222222),
                  side: const BorderSide(color: Colors.white12),
                  onPressed: () => _openPlayer(context, enriched),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    ChannelProvider provider,
    FavoritesProvider favProvider,
    ChannelLoadState state,
  ) {
    switch (state) {
      case ChannelLoadState.initial:
      case ChannelLoadState.loading:
        return const LoadingView();
      case ChannelLoadState.error:
        return ErrorView(
          message: provider.errorMessage ?? 'Erro ao carregar canais',
          onRetry: () => provider.retry(),
          showCacheInfo: true,
        );
      case ChannelLoadState.empty:
        return EmptyView(
          message: provider.allChannels.isEmpty
              ? 'Nenhum canal disponível. Verifique sua conexão.'
              : 'Nenhum canal corresponde aos filtros atuais.',
          onClearFilters: provider.clearFilters,
        );
      case ChannelLoadState.loaded:
        final channels = provider.filteredChannels;
        if (_isGrid) {
          return GridView.builder(
            padding: const EdgeInsets.all(8),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.9,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: channels.length,
            itemBuilder: (context, index) {
              final enriched = channels[index];
              final isFav = favProvider.isFavorite(enriched.channel.id);
              return ChannelGridCard(
                enrichedChannel: enriched,
                isFavorite: isFav,
                onTap: () => _openPlayer(context, enriched),
                onFavoriteToggle: () {
                    Haptics.success();
                    favProvider.toggleFavorite(enriched.channel.id);
                  },
              );
            },
          );
        } else {
          return ListView.builder(
            padding: const EdgeInsets.all(8),
            itemCount: channels.length,
            itemBuilder: (context, index) {
              final enriched = channels[index];
              final isFav = favProvider.isFavorite(enriched.channel.id);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ChannelCard(
                  enrichedChannel: enriched,
                  isFavorite: isFav,
                  onTap: () => _openPlayer(context, enriched),
                  onFavoriteToggle: () {
                    Haptics.success();
                    favProvider.toggleFavorite(enriched.channel.id);
                  },
                ),
              );
            },
          );
        }
    }
  }

  void _openPlayer(BuildContext context, EnrichedChannel enriched) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlayerScreen(enrichedChannel: enriched),
      ),
    );
  }

  String _formatDate(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}
