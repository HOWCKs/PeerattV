import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/m3u_channel.dart';
import '../models/m3u_playlist.dart';
import '../providers/m3u_playlist_provider.dart';
import '../widgets/search_bar.dart';
import 'm3u_manager_screen.dart';
import 'm3u_player_screen.dart';

/// Navegador de canais das listas M3U.
///
/// Sem [playlistId], mostra os canais de todas as listas habilitadas.
/// Com [playlistId], mostra apenas os canais da lista informada.
class M3uChannelBrowserScreen extends StatefulWidget {
  final String? playlistId;

  const M3uChannelBrowserScreen({super.key, this.playlistId});

  @override
  State<M3uChannelBrowserScreen> createState() => _M3uChannelBrowserScreenState();
}

class _M3uChannelBrowserScreenState extends State<M3uChannelBrowserScreen> {
  String _query = '';
  String? _selectedGroup;
  bool _isGrid = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<M3uPlaylistProvider>();
      if (!provider.loaded) provider.loadPlaylists();
      final playlist = widget.playlistId == null ? null : provider.playlistById(widget.playlistId!);
      if (playlist != null && playlist.enabled && provider.channelsFor(playlist.id).isEmpty) {
        provider.refreshPlaylist(playlist.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<M3uPlaylistProvider>();
    final playlist =
        widget.playlistId == null ? null : provider.playlistById(widget.playlistId!);

    final channels = _filter(provider, playlist);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.grid_view_rounded, color: Colors.lightBlueAccent, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                playlist?.name ?? 'Canais das Listas',
                style: const TextStyle(fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(_isGrid ? Icons.view_list : Icons.grid_view),
            onPressed: () => setState(() => _isGrid = !_isGrid),
            tooltip: 'Alternar visualização',
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: ChannelSearchBar(
              initialQuery: _query,
              onChanged: (q) => setState(() => _query = q),
              onClear: () => setState(() => _query = ''),
            ),
          ),
          SizedBox(
            height: 46,
            child: _buildGroupChips(provider),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Row(
              children: [
                Text(
                  '${channels.length} canais',
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
                const Spacer(),
                if (provider.isRefreshing(playlist?.id ?? '*'))
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
          ),
          Expanded(child: _buildBody(context, provider, playlist, channels)),
        ],
      ),
    );
  }

  List<M3uChannel> _filter(M3uPlaylistProvider provider, M3uPlaylist? playlist) {
    Iterable<M3uChannel> channels = playlist == null
        ? provider.combinedChannels
        : provider.channelsFor(playlist.id);

    if (_selectedGroup != null) {
      channels = channels.where((c) => c.group == _selectedGroup);
    }
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      channels = channels.where((c) =>
          c.name.toLowerCase().contains(q) ||
          (c.group?.toLowerCase().contains(q) ?? false));
    }
    final list = channels.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  Widget _buildGroupChips(M3uPlaylistProvider provider) {
    final groups = <String, int>{};
    for (final c in (widget.playlistId == null
        ? provider.combinedChannels
        : provider.channelsFor(widget.playlistId!))) {
      final g = c.group;
      if (g == null || g.isEmpty) continue;
      groups[g] = (groups[g] ?? 0) + 1;
    }
    final sorted = groups.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : a.key.toLowerCase().compareTo(b.key.toLowerCase());
      });
    final top = sorted.take(24).map((e) => e.key).toList();

    return ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: ActionChip(
            avatar: const Icon(Icons.category_rounded, size: 16, color: Colors.lightBlueAccent),
            label: const Text('Categorias ▾', style: TextStyle(fontSize: 11.5)),
            onPressed: () => _openCategorySheet(context, groups),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: ChoiceChip(
            label: const Text('Todos'),
            selected: _selectedGroup == null,
            selectedColor: Colors.lightBlueAccent,
            labelStyle: TextStyle(
              color: _selectedGroup == null ? Colors.black : Colors.white70,
              fontSize: 11.5,
            ),
            onSelected: (_) => setState(() => _selectedGroup = null),
          ),
        ),
        for (final g in top)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(
              label: Text('$g (${groups[g]})'),
              selected: _selectedGroup == g,
              selectedColor: Colors.lightBlueAccent,
              labelStyle: TextStyle(
                color: _selectedGroup == g ? Colors.black : Colors.white70,
                fontSize: 11.5,
              ),
              onSelected: (_) => setState(() => _selectedGroup = _selectedGroup == g ? null : g),
            ),
          ),
      ],
    );
  }

  Future<void> _openCategorySheet(
    BuildContext context,
    Map<String, int> groups,
  ) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF1B1B1F),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => _CategorySheet(groups: groups),
    );
    if (chosen != null) setState(() => _selectedGroup = chosen);
  }

  Widget _buildBody(
    BuildContext context,
    M3uPlaylistProvider provider,
    M3uPlaylist? playlist,
    List<M3uChannel> channels,
  ) {
    if (playlist != null) {
      final refreshing = provider.isRefreshing(playlist.id);

      if (refreshing && channels.isEmpty) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              CircularProgressIndicator(),
              SizedBox(height: 14),
              Text(
                'Atualizando lista…',
                style: TextStyle(color: Colors.white54, fontSize: 13),
              ),
            ],
          ),
        );
      }

      if (channels.isEmpty) {
        final error = playlist.lastError;
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  error != null ? Icons.error_outline_rounded : Icons.tv_off_outlined,
                  size: 54,
                  color: error != null
                      ? Colors.redAccent.withOpacity(0.75)
                      : Colors.white24,
                ),
                const SizedBox(height: 12),
                Text(
                  error != null ? 'Falha ao carregar a lista' : 'Lista vazia',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                if (error != null)
                  Text(
                    error,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                  ),
                const SizedBox(height: 6),
                const Text(
                  'Confira a URL no Gerenciador de M3U ou na tela de Add-ons. '
                  'No GitHub, prefira o link "raw" do arquivo.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white38, fontSize: 12),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Tentar novamente'),
                  onPressed: () => provider.refreshPlaylist(playlist.id),
                ),
              ],
            ),
          ),
        );
      }
    } else if (channels.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.tv_off_outlined, size: 54, color: Colors.white24),
              const SizedBox(height: 12),
              const Text(
                'Nenhuma lista habilitada.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white54, fontSize: 13),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                icon: const Icon(Icons.playlist_add_check_rounded),
                label: const Text('Abrir Gerenciador de M3U'),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const M3uManagerScreen()),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return _buildList(channels, playlist);
  }

  Widget _buildList(List<M3uChannel> channels, M3uPlaylist? playlist) {
    if (channels.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.tv_off_outlined, size: 54, color: Colors.white24),
            const SizedBox(height: 12),
            Text(
              widget.playlistId != null
                  ? 'Lista vazia ou ainda não carregada.'
                  : 'Nenhuma lista habilitada.\nAdicione listas no Gerenciador de M3U.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white54, fontSize: 13),
            ),
          ],
        ),
      );
    }

    if (_isGrid) {
      return GridView.builder(
        padding: const EdgeInsets.all(10),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 190,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.05,
        ),
        itemCount: channels.length,
        itemBuilder: (context, index) => _ChannelGridTile(
          channel: channels[index],
          showPlaylist: playlist == null,
          onTap: () => _openPlayer(context, channels, index),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(10),
      itemCount: channels.length,
      separatorBuilder: (_, __) => const SizedBox(height: 6),
      itemBuilder: (context, index) => _ChannelListTile(
        channel: channels[index],
        showPlaylist: playlist == null,
        onTap: () => _openPlayer(context, channels, index),
      ),
    );
  }

  void _openPlayer(BuildContext context, List<M3uChannel> channels, int index) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => M3uPlayerScreen(channels: channels, initialIndex: index),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tiles
// ---------------------------------------------------------------------------

class _ChannelLogo extends StatelessWidget {
  final M3uChannel channel;
  final double size;

  const _ChannelLogo({required this.channel, required this.size});

  @override
  Widget build(BuildContext context) {
    if (channel.logo != null && channel.logo!.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: channel.logo!,
        width: size,
        height: size,
        fit: BoxFit.contain,
        fadeInDuration: const Duration(milliseconds: 150),
        errorWidget: (_, __, ___) => const Icon(Icons.tv_rounded, color: Colors.white38),
        placeholder: (_, __) => const Center(
          child: SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    return const Icon(Icons.tv_rounded, color: Colors.white38);
  }
}

class _ChannelGridTile extends StatelessWidget {
  final M3uChannel channel;
  final bool showPlaylist;
  final VoidCallback onTap;

  const _ChannelGridTile({
    required this.channel,
    required this.showPlaylist,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(child: _ChannelLogo(channel: channel, size: 56)),
              const SizedBox(height: 6),
              Text(
                channel.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white),
              ),
              const SizedBox(height: 2),
              Text(
                showPlaylist
                    ? (channel.playlistName.isEmpty ? channel.group ?? '' : channel.playlistName)
                    : (channel.group ?? ''),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10, color: Colors.white38),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChannelListTile extends StatelessWidget {
  final M3uChannel channel;
  final bool showPlaylist;
  final VoidCallback onTap;

  const _ChannelListTile({
    required this.channel,
    required this.showPlaylist,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: SizedBox(width: 44, height: 36, child: _ChannelLogo(channel: channel, size: 36)),
        title: Text(
          channel.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13.5, color: Colors.white),
        ),
        subtitle: Text(
          showPlaylist
              ? '${channel.playlistName}${channel.group != null ? ' • ${channel.group}' : ''}'
              : (channel.group ?? ''),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11),
        ),
        trailing: const Icon(Icons.play_circle_outline_rounded, color: Colors.lightBlueAccent),
        onTap: onTap,
      ),
    );
  }
}


/// Bottom sheet com TODAS as categorias da(s) lista(s), com busca e contagem.
class _CategorySheet extends StatefulWidget {
  final Map<String, int> groups;

  const _CategorySheet({required this.groups});

  @override
  State<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<_CategorySheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final entries = widget.groups.entries
        .where((e) =>
            _query.isEmpty ||
            e.key.toLowerCase().contains(_query.toLowerCase()))
        .toList()
      ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase()));

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.75,
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: TextField(
                autofocus: true,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search, size: 20),
                  hintText: 'Buscar categoria (${widget.groups.length})',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
            Expanded(
              child: entries.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Nenhuma categoria encontrada.',
                          style: TextStyle(color: Colors.white38)),
                    )
                  : ListView.builder(
                      itemCount: entries.length,
                      itemBuilder: (context, index) {
                        final e = entries[index];
                        return ListTile(
                          dense: true,
                          title: Text(e.key,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13.5)),
                          trailing: Text('${e.value}',
                              style: const TextStyle(
                                  fontSize: 11, color: Colors.white38)),
                          onTap: () => Navigator.pop(context, e.key),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
