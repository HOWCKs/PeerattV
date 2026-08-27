import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/channel_provider.dart';
import '../providers/favorites_provider.dart';
import '../widgets/channel_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_view.dart';
import 'home_screen.dart';
import 'player_screen.dart';

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text('Favoritos'),
        actions: [
          Consumer<FavoritesProvider>(
            builder: (context, favProvider, _) {
              if (favProvider.favorites.isEmpty) return const SizedBox.shrink();
              return IconButton(
                icon: const Icon(Icons.clear_all),
                tooltip: 'Limpar favoritos',
                onPressed: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      backgroundColor: const Color(0xFF1E1E1E),
                      title: const Text('Limpar favoritos?', style: TextStyle(color: Colors.white)),
                      content: const Text('Deseja remover todos os favoritos?', style: TextStyle(color: Colors.white70)),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Limpar')),
                      ],
                    ),
                  );
                  if (confirm == true) {
                    await favProvider.clearFavorites();
                  }
                },
              );
            },
          ),
        ],
      ),
      body: Consumer2<ChannelProvider, FavoritesProvider>(
        builder: (context, channelProvider, favProvider, _) {
          final favIds = favProvider.favorites;
          if (favIds.isEmpty) {
            return EmptyStateWidget(
              icon: Icons.favorite_rounded,
              iconColor: const Color(0xFFD81B60),
              title: 'Nenhum favorito ainda',
              message: 'Toque no coração em qualquer canal — na TV ao Vivo '
                  'ou nas suas listas — para salvá-lo aqui.',
              actionLabel: 'Explorar TV ao Vivo',
              onAction: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const HomeScreen())),
              ),
            );
          }

          final allChannels = channelProvider.allChannels;
          final favChannels = allChannels.where((e) => favIds.contains(e.channel.id)).toList();

          if (favChannels.isEmpty) {
            return EmptyView(
              message: 'Favoritos salvos, mas canais não carregados.\nTente atualizar a lista.',
              onClearFilters: () => channelProvider.loadChannels(forceRefresh: true),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(8),
            itemCount: favChannels.length,
            itemBuilder: (context, index) {
              final enriched = favChannels[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ChannelCard(
                  enrichedChannel: enriched,
                  isFavorite: true,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => PlayerScreen(enrichedChannel: enriched)),
                    );
                  },
                  onFavoriteToggle: () => favProvider.toggleFavorite(enriched.channel.id),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
