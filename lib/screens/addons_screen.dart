import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/addon.dart';
import '../providers/addon_provider.dart';
import '../providers/m3u_playlist_provider.dart';
import '../services/addon_service.dart';

/// Tela de Add-ons estilo Kodi com três abas:
/// - Instalados: gerencia add-ons instalados (ativar/desativar/desinstalar);
/// - Catálogo: presets embutidos (Vikings, KelTec, iptv-org...);
/// - Repositórios: adiciona/gerencia repositórios por URL (manifest ou M3U).
class AddonsScreen extends StatelessWidget {
  const AddonsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Row(
            children: [
              Icon(Icons.extension_rounded, color: Colors.deepOrangeAccent),
              SizedBox(width: 8),
              Text('Add-ons', style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
          bottom: const TabBar(
            indicatorColor: Colors.deepOrangeAccent,
            tabs: [
              Tab(text: 'Instalados'),
              Tab(text: 'Catálogo'),
              Tab(text: 'Repositórios'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _InstalledTab(),
            _CatalogTab(),
            _ReposTab(),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Aba: Instalados
// ---------------------------------------------------------------------------

class _InstalledTab extends StatelessWidget {
  const _InstalledTab();

  @override
  Widget build(BuildContext context) {
    final addons = context.watch<AddonProvider>().installed;
    if (addons.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.extension_off_outlined, size: 56, color: Colors.white24),
              const SizedBox(height: 12),
              const Text(
                'Nenhum add-on instalado',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white70),
              ),
              const SizedBox(height: 6),
              const Text(
                'Instale do catálogo ou adicione um repositório\ncolaborativo (Vikings, KelTec, etc.).',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.white38),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: addons.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final addon = addons[index];
        return _AddonCard(addon: addon);
      },
    );
  }
}

class _AddonCard extends StatelessWidget {
  final Addon addon;

  const _AddonCard({required this.addon});

  @override
  Widget build(BuildContext context) {
    final provider = context.read<AddonProvider>();
    final m3uProvider = context.read<M3uPlaylistProvider>();

    return Card(
      child: ListTile(
        leading: _leadingIcon(addon),
        title: Text(
          addon.name,
          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${addon.typeLabel} • v${addon.version ?? '?'} • ${addon.repoName}',
                style: const TextStyle(fontSize: 11.5, color: Colors.white54),
              ),
              if (addon.description != null && addon.description!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    addon.description!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: Colors.white38),
                  ),
                ),
            ],
          ),
        ),
        isThreeLine: true,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Switch(
              value: addon.enabled,
              activeColor: Colors.deepOrangeAccent,
              onChanged: (value) async {
                await provider.setAddonEnabled(addon.id, value);
                if (addon.type == AddonType.playlist) {
                  final updated = provider.byId(addon.id);
                  if (updated != null) {
                    await m3uProvider.upsertFromAddon(updated);
                    if (value) await m3uProvider.refreshPlaylist('addon:${addon.id}');
                  }
                }
              },
            ),
            PopupMenuButton<String>(
              color: const Color(0xFF2A2A2A),
              onSelected: (action) async {
                switch (action) {
                  case 'refresh':
                    if (addon.type == AddonType.playlist) {
                      final messenger = ScaffoldMessenger.of(context);
                      final updated = provider.byId(addon.id);
                      if (updated != null) {
                        await m3uProvider.upsertFromAddon(updated);
                      }
                      await m3uProvider.refreshPlaylist('addon:${addon.id}');
                      messenger.showSnackBar(
                        SnackBar(content: Text(m3uProvider.lastMessage ?? 'Lista atualizada.')),
                      );
                    }
                    break;
                  case 'details':
                    _showDetails(context, addon);
                    break;
                  case 'uninstall':
                    final confirmed = await _confirm(
                      context,
                      'Desinstalar "${addon.name}"?',
                      'A lista M3U correspondente também será removida.',
                    );
                    if (confirmed == true) {
                      await provider.uninstallAddon(addon.id);
                      if (addon.type == AddonType.playlist) {
                        await m3uProvider.removeAddonPlaylist(addon.id);
                      }
                    }
                    break;
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'refresh', child: Text('Atualizar lista')),
                PopupMenuItem(value: 'details', child: Text('Detalhes')),
                PopupMenuItem(value: 'uninstall', child: Text('Desinstalar')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _leadingIcon(Addon addon) {
    if (addon.type == AddonType.epg) {
      return const CircleAvatar(
        backgroundColor: Color(0xFF263238),
        child: Icon(Icons.calendar_month_rounded, color: Colors.tealAccent),
      );
    }
    if (addon.iconUrl != null && addon.iconUrl!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: CachedNetworkImage(
          imageUrl: addon.iconUrl!,
          width: 44,
          height: 44,
          fit: BoxFit.cover,
          errorWidget: (_, __, ___) => _defaultIcon,
        ),
      );
    }
    return _defaultIcon;
  }

  static const Widget _defaultIcon = CircleAvatar(
    backgroundColor: Color(0xFF33261A),
    child: Icon(Icons.playlist_play_rounded, color: Colors.deepOrangeAccent),
  );

  void _showDetails(BuildContext context, Addon addon) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(addon.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Tipo: ${addon.typeLabel}', style: const TextStyle(fontSize: 13)),
            Text('Versão: ${addon.version ?? '—'}', style: const TextStyle(fontSize: 13)),
            Text('Autor: ${addon.author ?? '—'}', style: const TextStyle(fontSize: 13)),
            Text('Origem: ${addon.repoName}', style: const TextStyle(fontSize: 13)),
            if (addon.epgUrl != null)
              Text('EPG: ${addon.epgUrl}', style: const TextStyle(fontSize: 12)),
            const SizedBox(height: 10),
            const Text('URL:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            Text(addon.url, style: const TextStyle(fontSize: 11, color: Colors.white54)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fechar')),
        ],
      ),
    );
  }
}

Future<bool?> _confirm(BuildContext context, String title, String message) {
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirmar')),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// Aba: Catálogo
// ---------------------------------------------------------------------------

class _CatalogTab extends StatelessWidget {
  const _CatalogTab();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AddonProvider>();
    final catalog = AddonService.catalog;

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: catalog.length,
      itemBuilder: (context, index) {
        final entry = catalog[index];
        final installed = provider.isInstalled(entry.id);
        return _CatalogCard(entry: entry, installed: installed);
      },
    );
  }
}

class _CatalogCard extends StatelessWidget {
  final AddonCatalogEntry entry;
  final bool installed;

  const _CatalogCard({required this.entry, required this.installed});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: entry.community ? const Color(0xFF33261A) : const Color(0xFF263238),
          child: Text(entry.emoji, style: const TextStyle(fontSize: 20)),
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                entry.name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: entry.community
                    ? Colors.deepOrange.withOpacity(0.18)
                    : Colors.teal.withOpacity(0.18),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                entry.community ? 'Comunidade' : 'Oficial',
                style: TextStyle(
                  fontSize: 9.5,
                  color: entry.community ? Colors.deepOrangeAccent : Colors.tealAccent,
                ),
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            entry.description,
            style: const TextStyle(fontSize: 11.5, color: Colors.white54),
          ),
        ),
        isThreeLine: true,
        trailing: installed
            ? const Icon(Icons.check_circle, color: Colors.tealAccent)
            : FilledButton.tonal(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.deepOrange.withOpacity(0.16),
                  foregroundColor: Colors.deepOrangeAccent,
                ),
                onPressed: () => _install(context),
                child: const Text('Instalar'),
              ),
      ),
    );
  }

  Future<void> _install(BuildContext context) async {
    final provider = context.read<AddonProvider>();
    final m3uProvider = context.read<M3uPlaylistProvider>();
    final messenger = ScaffoldMessenger.of(context);

    String url = entry.presetUrl ?? '';
    if (url.isEmpty) {
      final input = await _askUrl(context);
      if (input == null || input.trim().isEmpty) return;
      url = input.trim();
    }

    final addon = entry.toAddon().copyWith(url: url);
    final ok = await provider.installAddon(addon);
    if (!ok) return;

    if (addon.type == AddonType.playlist) {
      await m3uProvider.upsertFromAddon(addon);
      unawaited(m3uProvider.refreshPlaylist('addon:${addon.id}'));
      messenger.showSnackBar(SnackBar(
        content: Text('Add-on "${addon.name}" instalado. Baixando lista…'),
      ));
    }
  }

  Future<String?> _askUrl(BuildContext context) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Instalar ${entry.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              entry.description,
              style: const TextStyle(fontSize: 12.5, color: Colors.white60),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: TextInputType.url,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'URL do repositório ou lista',
                hintText: entry.urlHint,
                border: const OutlineInputBorder(),
                helperText: 'Manifest JSON (addons.json) ou arquivo .m3u',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Instalar'),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Aba: Repositórios
// ---------------------------------------------------------------------------

class _ReposTab extends StatelessWidget {
  const _ReposTab();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AddonProvider>();
    final repos = provider.repos;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Repositórios no estilo Kodi: informe a URL de um manifest '
                  '(addons.json) ou de um arquivo M3U.',
                  style: const TextStyle(fontSize: 12, color: Colors.white54),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.deepOrange,
                foregroundColor: Colors.white,
              ),
              icon: provider.busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.add_link_rounded),
              label: Text(provider.busy ? 'Baixando repositório…' : 'Adicionar repositório'),
              onPressed: provider.busy ? null : () => _addRepo(context),
            ),
          ),
        ),
        if (provider.lastError != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              provider.lastError!,
              style: const TextStyle(color: Colors.redAccent, fontSize: 12),
            ),
          ),
        Expanded(
          child: repos.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.inventory_2_outlined, size: 48, color: Colors.white24),
                      const SizedBox(height: 10),
                      const Text(
                        'Nenhum repositório adicionado',
                        style: TextStyle(color: Colors.white54),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: repos.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final repo = repos[index];
                    final installedCount =
                        provider.installedByRepo(repo.id).length;
                    return _RepoCard(repo: repo, installedCount: installedCount);
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _addRepo(BuildContext context) async {
    final controller = TextEditingController();
    final url = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Adicionar repositório'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Cole a URL do repositório. Formatos aceitos: manifest JSON '
              '(com "repository" e "addons") ou um arquivo .m3u direto.',
              style: TextStyle(fontSize: 12.5, color: Colors.white60),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: TextInputType.url,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'URL do repositório',
                hintText: 'https://raw.githubusercontent.com/usuario/repo/main/addons.json',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Adicionar'),
          ),
        ],
      ),
    );
    if (url == null || url.trim().isEmpty) return;
    if (!context.mounted) return;
    await context.read<AddonProvider>().addRepo(url.trim());
  }
}

class _RepoCard extends StatelessWidget {
  final AddonRepo repo;
  final int installedCount;

  const _RepoCard({required this.repo, required this.installedCount});

  @override
  Widget build(BuildContext context) {
    final provider = context.read<AddonProvider>();
    final m3uProvider = context.read<M3uPlaylistProvider>();

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.folder_special_rounded, color: Colors.deepOrangeAccent, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    repo.name,
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  tooltip: 'Remover repositório',
                  icon: const Icon(Icons.delete_outline, color: Colors.white38, size: 20),
                  onPressed: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: Text('Remover "${repo.name}"?'),
                        content: const Text(
                          'Os add-ons instalados deste repositório também serão desinstalados.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Cancelar'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Remover'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed == true) {
                      // Captura os add-ons ANTES da remoção para limpar as listas.
                      final repoAddons = provider
                          .installedByRepo(repo.id)
                          .where((a) => a.type == AddonType.playlist)
                          .toList();
                      await provider.removeRepo(repo.id);
                      for (final addon in repoAddons) {
                        await m3uProvider.removeAddonPlaylist(addon.id);
                      }
                    }
                  },
                ),
              ],
            ),
            Text(
              repo.url,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Colors.white38),
            ),
            const SizedBox(height: 4),
            Text(
              '$installedCount add-on(s) instalado(s)'
              '${repo.lastRefresh != null ? ' • verificado ${_fmt(repo.lastRefresh!)}' : ''}',
              style: const TextStyle(fontSize: 11, color: Colors.white54),
            ),
          ],
        ),
      ),
    );
  }

  String _fmt(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')} '
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
}
