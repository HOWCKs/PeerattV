import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/enriched_channel.dart';
import '../providers/channel_provider.dart';
import '../providers/favorites_provider.dart';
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
      context.read<ChannelProvider>().loadChannels();
    });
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
            Text('PeerattV', style: TextStyle(fontWeight: FontWeight.bold)),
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
      body: Consumer2<ChannelProvider, FavoritesProvider>(
        builder: (context, channelProvider, favoritesProvider, child) {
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
                      onChanged: (q) => channelProvider.setSearchQuery(q),
                      onClear: () => channelProvider.setSearchQuery(''),
                    ),
                    const SizedBox(height: 12),
                    FilterChips(
                      countries: channelProvider.availableCountries,
                      categories: channelProvider.availableCategories,
                      selectedCountry: channelProvider.selectedCountry,
                      selectedCategory: channelProvider.selectedCategory,
                      onCountryChanged: channelProvider.setCountry,
                      onCategoryChanged: channelProvider.setCategory,
                      onClearFilters: channelProvider.clearFilters,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(
                          '${channelProvider.filteredChannels.length} canais',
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
              const Divider(height: 1, color: Colors.white12),
              // Content
              Expanded(
                child: _buildContent(context, channelProvider, favoritesProvider, state),
              ),
            ],
          );
        },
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
          message: provider.errorMessage ?? 'Erro desconhecido ao carregar canais',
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
                onFavoriteToggle: () => favProvider.toggleFavorite(enriched.channel.id),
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
                  onFavoriteToggle: () => favProvider.toggleFavorite(enriched.channel.id),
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
