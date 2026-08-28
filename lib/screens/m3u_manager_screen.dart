import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/m3u_playlist.dart';
import '../providers/settings_provider.dart';
import '../ui/neu.dart';
import '../utils/haptics.dart';
import '../widgets/app_snackbars.dart';
import '../widgets/empty_state.dart';
import 'addons_screen.dart';
import '../providers/addon_provider.dart';
import '../providers/m3u_playlist_provider.dart';
import 'm3u_channel_browser_screen.dart';

/// Gerenciador de listas M3U: adicionar (URL), ativar/desativar, atualizar,
/// renomear, excluir e navegar pelos canais.
class M3uManagerScreen extends StatefulWidget {
  const M3uManagerScreen({super.key});

  @override
  State<M3uManagerScreen> createState() => _M3uManagerScreenState();
}

class _M3uManagerScreenState extends State<M3uManagerScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<M3uPlaylistProvider>();
      if (!provider.loaded) provider.loadPlaylists();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<M3uPlaylistProvider>();
    final addonProvider = context.watch<AddonProvider>();
    final playlists = provider.playlists;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.playlist_add_check_rounded, color: Colors.tealAccent),
            SizedBox(width: 8),
            Text('Gerenciador de M3U', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Atualizar todas',
            icon: provider.busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync),
            onPressed: provider.busy || playlists.isEmpty
                ? null
                : () async {
                    await context.read<M3uPlaylistProvider>().refreshAll();
                    if (context.mounted) {
                      AppSnack.info(context,
                          provider.lastMessage ?? 'Listas atualizadas.');
                    }
                  },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: NeuTheme.bg(context.watch<SettingsProvider>().oledEnabled),
        foregroundColor: NeuTheme.accent2,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: NeuTheme.accent2.withOpacity(0.5)),
        ),
        icon: const Icon(Icons.add_link_rounded),
        label: const Text('Adicionar lista',
            style: TextStyle(fontWeight: FontWeight.bold)),
        onPressed: () => _showAddDialog(context),
      ),
      body: Column(
        children: [
          if (provider.lastError != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.redAccent.withOpacity(0.4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Colors.redAccent, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        provider.lastError!,
                        style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                      ),
                    ),
                    InkWell(
                      onTap: provider.clearMessages,
                      child: const Icon(Icons.close, size: 16, color: Colors.redAccent),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: playlists.isEmpty
                ? _buildEmpty(context)
                : ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: playlists.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final playlist = playlists[index];
                      return _PlaylistCard(
                        playlist: playlist,
                        addonName: _addonNameFor(addonProvider, playlist),
                        onOpen: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => M3uChannelBrowserScreen(playlistId: playlist.id),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  String? _addonNameFor(AddonProvider addonProvider, M3uPlaylist playlist) {
    final addonId = playlist.addonId;
    if (addonId == null) return null;
    return addonProvider.byId(addonId)?.name;
  }

  Widget _buildEmpty(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            EmptyStateWidget(
              icon: Icons.video_library_outlined,
              iconColor: const Color(0xFF00897B),
              title: 'Nenhuma lista M3U',
              message: 'Adicione uma playlist por URL (.m3u/.m3u8) ou '
                  'instale add-ons no catálogo — os canais aparecem aqui '
                  'com categorias.',
              actionLabel: 'Instalar add-ons do catálogo',
              onAction: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AddonsScreen()),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    final epgCtrl = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Adicionar lista M3U'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nome (opcional)',
                  hintText: 'Ex.: Minha Lista VIP',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: urlCtrl,
                keyboardType: TextInputType.url,
                autofocus: nameCtrl.text.isEmpty,
                decoration: const InputDecoration(
                  labelText: 'URL da playlist *',
                  hintText: 'https://exemplo.com/lista.m3u',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: epgCtrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'EPG XMLTV (opcional)',
                  hintText: 'https://exemplo.com/epg.xml.gz',
                  border: OutlineInputBorder(),
                  helperText: 'Se a lista já informar url-tvg, pode deixar vazio',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.tealAccent, foregroundColor: Colors.black),
            onPressed: () async {
              final url = urlCtrl.text.trim();
              Navigator.pop(ctx);
              if (url.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Informe a URL da lista.')),
                );
                return;
              }
              final provider = context.read<M3uPlaylistProvider>();
              final playlist = await provider.addPlaylist(
                name: nameCtrl.text,
                url: url,
                epgUrl: epgCtrl.text,
              );
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    playlist == null
                        ? (provider.lastError ?? 'Falha ao carregar a lista.')
                        : '${playlist.name}: ${playlist.channelCount} canais carregados.',
                  ),
                ),
              );
            },
            child: const Text('Adicionar'),
          ),
        ],
      ),
    );
  }
}

class _PlaylistCard extends StatelessWidget {
  final M3uPlaylist playlist;
  final String? addonName;
  final VoidCallback onOpen;

  const _PlaylistCard({
    required this.playlist,
    this.addonName,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<M3uPlaylistProvider>();
    final refreshing = provider.isRefreshing(playlist.id);

    final oled = context.watch<SettingsProvider>().oledEnabled;
    return NeuBox(
      oled: oled,
      borderRadius: BorderRadius.circular(16),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Haptics.light();
          onOpen();
        },
        child: Padding(
          padding: EdgeInsets.zero,
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ===== Cabeçalho: identidade + ações =====
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.tealAccent.withOpacity(0.25),
                          Colors.teal.withOpacity(0.15),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: Colors.tealAccent.withOpacity(0.3)),
                    ),
                    child: Icon(
                      playlist.isFromAddon
                          ? Icons.extension_rounded
                          : Icons.link_rounded,
                      size: 20,
                      color: playlist.enabled ? Colors.tealAccent : Colors.white24,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (playlist.favorite) ...[
                              const Icon(Icons.star_rounded,
                                  size: 15, color: Colors.amberAccent),
                              const SizedBox(width: 4),
                            ],
                            Expanded(
                              child: Text(
                                playlist.name,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: playlist.enabled
                                      ? Colors.white
                                      : Colors.white38,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Adicionada em ${_addedLabel(playlist.addedAt)}',
                          style: const TextStyle(
                              fontSize: 10.5, color: Colors.white30),
                        ),
                      ],
                    ),
                  ),
                  // ⭐ Favoritar
                  IconButton(
                    tooltip: playlist.favorite
                        ? 'Remover dos favoritos'
                        : 'Favoritar lista',
                    icon: Icon(
                      playlist.favorite
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      size: 22,
                      color: playlist.favorite
                          ? Colors.amberAccent
                          : Colors.white24,
                    ),
                    onPressed: () {
                      Haptics.success();
                      context.read<M3uPlaylistProvider>().toggleFavorite(playlist.id);
                    },
                  ),
                  // ⋮ Menu: renomear, atualizar, excluir
                  PopupMenuButton<String>(
                    tooltip: 'Opções da lista',
                    color: const Color(0xFF2A2A2A),
                    onSelected: (action) async {
                      switch (action) {
                        case 'open':
                          onOpen();
                          break;
                        case 'rename':
                          _renameDialog(context);
                          break;
                        case 'refresh':
                          Haptics.light();
                          await context
                              .read<M3uPlaylistProvider>()
                              .refreshPlaylist(playlist.id);
                          break;
                        case 'remove':
                          _confirmRemove(context);
                          break;
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'open',
                        child: Row(children: [
                          Icon(Icons.tv_rounded, size: 18),
                          SizedBox(width: 8),
                          Text('Ver canais'),
                        ]),
                      ),
                      PopupMenuItem(
                        value: 'rename',
                        child: Row(children: [
                          Icon(Icons.edit_rounded, size: 18),
                          SizedBox(width: 8),
                          Text('Renomear'),
                        ]),
                      ),
                      PopupMenuItem(
                        value: 'refresh',
                        child: Row(children: [
                          Icon(Icons.sync_rounded, size: 18),
                          SizedBox(width: 8),
                          Text('Atualizar agora'),
                        ]),
                      ),
                      PopupMenuItem(
                        value: 'remove',
                        child: Row(children: [
                          Icon(Icons.delete_outline, size: 18),
                          SizedBox(width: 8),
                          Text('Excluir lista'),
                        ]),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                playlist.url,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: Colors.white38),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _badge(
                    playlist.channelCount > 0
                        ? '${playlist.channelCount} canais'
                        : 'sem canais',
                    color: playlist.channelCount > 0
                        ? Colors.tealAccent
                        : Colors.white24,
                  ),
                  if (playlist.isFromAddon)
                    _badge('Add-on: ${addonName ?? 'externo'}',
                        color: Colors.deepOrangeAccent),
                  if (playlist.lastUpdated != null)
                    _badge('Atualizada ${_ago(playlist.lastUpdated!)}',
                        color: Colors.blueGrey),
                  if (playlist.epgUrl != null)
                    _badge('EPG ✔', color: Colors.lightGreen),
                ],
              ),
              if (refreshing)
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Row(
                    children: [
                      SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2)),
                      SizedBox(width: 8),
                      Text('Baixando e processando a lista…',
                          style: TextStyle(fontSize: 11, color: Colors.white38)),
                    ],
                  ),
                ),
              if (playlist.lastError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    playlist.lastError!,
                    style: const TextStyle(fontSize: 11, color: Colors.redAccent),
                  ),
                ),
              const SizedBox(height: 8),
              // ===== CTA: onde acessar o conteúdo (affordance clara) =====
              SizedBox(
                width: double.infinity,
                child: NeuPressable(
                  oled: oled,
                  accentBorder: NeuTheme.accent2,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  onPressed: () {
                    Haptics.medium();
                    onOpen();
                  },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [
                      Icon(Icons.tv_rounded,
                          size: 18, color: NeuTheme.accent2),
                      SizedBox(width: 8),
                      Text(
                        'Ver canais desta lista',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: NeuTheme.accent2),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _renameDialog(BuildContext context) {
    final controller = TextEditingController(text: playlist.name);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Renomear lista'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nome da lista',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                context.read<M3uPlaylistProvider>().renamePlaylist(playlist.id, name);
                AppSnack.success(context, 'Lista renomeada.');
              }
              Navigator.pop(ctx);
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
  }

  void _confirmRemove(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Excluir "${playlist.name}"?'),
        content: const Text(
          'Os canais em cache desta lista também serão removidos. '
          'Listas vindas de add-ons devem ser removidas pela tela de Add-ons.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      Haptics.medium();
      await context.read<M3uPlaylistProvider>().removePlaylist(playlist.id);
    }
  }

  Widget _badge(String text, {required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.13),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 10.5, color: color, fontWeight: FontWeight.w600),
      ),
    );
  }

  String _ago(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'agora';
    if (diff.inMinutes < 60) return 'há ${diff.inMinutes}min';
    if (diff.inHours < 24) return 'há ${diff.inHours}h';
    return 'há ${diff.inDays}d';
  }

  String _addedLabel(DateTime? dt) {
    if (dt == null) return '—';
    final d = dt.toLocal();
    const months = [
      'jan', 'fev', 'mar', 'abr', 'mai', 'jun',
      'jul', 'ago', 'set', 'out', 'nov', 'dez'
    ];
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    return '${d.day} ${months[d.month - 1]} ${d.year} às $hh:$mm';
  }
}
