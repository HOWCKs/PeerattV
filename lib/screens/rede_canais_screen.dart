import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/rede_canais_channel.dart';
import '../providers/rede_canais_provider.dart';
import '../widgets/error_view.dart';
import '../widgets/loading_view.dart';
import '../widgets/search_bar.dart';
import 'rede_canais_player_screen.dart';

class RedeCanaisScreen extends StatefulWidget {
  const RedeCanaisScreen({super.key});

  @override
  State<RedeCanaisScreen> createState() => _RedeCanaisScreenState();
}

class _RedeCanaisScreenState extends State<RedeCanaisScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<RedeCanaisProvider>().loadChannels();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text('RedeCanais'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Atualizar canais',
            onPressed: () => context.read<RedeCanaisProvider>().loadChannels(),
          ),
        ],
      ),
      body: Consumer<RedeCanaisProvider>(
        builder: (context, provider, _) {
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                child: ChannelSearchBar(
                  initialQuery: provider.searchQuery,
                  onChanged: provider.setSearchQuery,
                  onClear: provider.clearSearch,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Row(
                  children: [
                    Text(
                      '${provider.filteredChannels.length} canais encontrados',
                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                    const Spacer(),
                    if (provider.lastUpdated != null)
                      Text(
                        'Atualizado: ${_formatTime(provider.lastUpdated!)}',
                        style: const TextStyle(color: Colors.white30, fontSize: 10),
                      ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Colors.white12),
              Expanded(child: _buildContent(provider)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildContent(RedeCanaisProvider provider) {
    if (provider.state == RedeCanaisLoadState.initial ||
        (provider.state == RedeCanaisLoadState.loading && provider.channels.isEmpty)) {
      return const LoadingView(message: 'Carregando canais do RedeCanais...');
    }

    if (provider.state == RedeCanaisLoadState.error && provider.channels.isEmpty) {
      return ErrorView(
        message: provider.errorMessage ?? 'Não foi possível carregar o catálogo.',
        onRetry: provider.retry,
      );
    }

    final channels = provider.filteredChannels;
    if (channels.isEmpty) {
      return EmptyView(
        message: provider.searchQuery.isEmpty
            ? 'Nenhum canal disponível no site no momento.'
            : 'Nenhum canal corresponde à busca.',
        onClearFilters: provider.searchQuery.isEmpty ? null : provider.clearSearch,
      );
    }

    return RefreshIndicator(
      onRefresh: provider.loadChannels,
      child: ListView.builder(
        padding: const EdgeInsets.all(8),
        itemCount: channels.length,
        itemBuilder: (context, index) {
          final channel = channels[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _RedeCanaisChannelCard(
              channel: channel,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => RedeCanaisPlayerScreen(channel: channel),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  String _formatTime(DateTime date) {
    return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
}

class _RedeCanaisChannelCard extends StatelessWidget {
  final RedeCanaisChannel channel;
  final VoidCallback onTap;

  const _RedeCanaisChannelCard({required this.channel, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFF1E1E1E),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Colors.white10),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: Colors.white10,
                  borderRadius: BorderRadius.circular(10),
                ),
                clipBehavior: Clip.antiAlias,
                child: channel.logoUrl != null
                    ? CachedNetworkImage(
                        imageUrl: channel.logoUrl!,
                        fit: BoxFit.contain,
                        placeholder: (context, url) => const Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                        errorWidget: (context, url, error) => const Icon(
                          Icons.tv,
                          color: Colors.white38,
                        ),
                      )
                    : const Icon(Icons.tv, color: Colors.white38),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      channel.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        if (channel.number != null) ...[
                          Text(
                            'Canal ${channel.number}',
                            style: const TextStyle(color: Colors.white54, fontSize: 11),
                          ),
                          const SizedBox(width: 8),
                        ],
                        const Icon(Icons.circle, color: Colors.redAccent, size: 7),
                        const SizedBox(width: 4),
                        const Text(
                          'Ao vivo',
                          style: TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.play_circle_outline, color: Colors.tealAccent, size: 28),
            ],
          ),
        ),
      ),
    );
  }
}
