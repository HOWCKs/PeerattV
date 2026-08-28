import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/addon.dart';
import '../providers/addon_provider.dart';
import '../providers/m3u_playlist_provider.dart';
import '../services/kodi_addon_analyzer.dart';
import '../services/addon_service.dart';
import '../providers/settings_provider.dart';
import '../ui/neu.dart';
import '../widgets/app_snackbars.dart';
import '../widgets/empty_state.dart';
import '../services/kodi_repo_service.dart';
import '../services/kodi_settings_service.dart';
import 'kodi_settings_page.dart';

/// Tela de Add-ons estilo Kodi com três abas:
/// - Instalados: gerencia add-ons instalados (ativar/desativar/desinstalar);
/// - Catálogo: presets embutidos (Vikings, KelTec, iptv-org...);
/// - Repositórios: adiciona/gerencia repositórios por URL e instala o
///   conteúdo deles (como no Kodi).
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
// Instalação compartilhada (catálogo e repositórios)
// ---------------------------------------------------------------------------

class AddonInstaller {
  /// Instala o add-on conforme o tipo:
  /// - playlist: cria/sincroniza a lista M3U e baixa o conteúdo na hora;
  /// - repository (Kodi): registra a fonte (addons.xml) para navegar/instalar;
  /// - kodi (plugin/script Python): guarda no catálogo de instalados.
  static Future<void> install(
    BuildContext context,
    Addon addon, {
    bool silent = false,
  }) async {
    final provider = context.read<AddonProvider>();
    final m3u = context.read<M3uPlaylistProvider>();
    final messenger = ScaffoldMessenger.of(context);

    await provider.installAddon(addon);

    switch (addon.type) {
      case AddonType.repository:
        final infoUrl = addon.repoInfoUrl ?? addon.url;
        final addons = await provider.addRepo(infoUrl, name: addon.name);
          if (silent) return;
        if (addons.isEmpty) {
          AppSnack.error(
              context,
              'Repositório "${addon.name}" instalado, mas a fonte falhou: '
                  '${provider.lastError ?? "sem resposta"}.');
        } else {
          AppSnack.success(
              context,
              'Repositório "${addon.name}" adicionado — '
                  '${addons.length} add-on(s) na aba Repositórios.');
        }
        return;

      case AddonType.kodi:
        if (silent) return;
        messenger.showSnackBar(SnackBar(
          content: Text(
              '"${addon.name}" no catálogo de instalados. Plugins Kodi são '
              'Python e rodam no Kodi; no PeerattV o conteúdo reproduzível '
              'vem de listas M3U e repositórios.'),
        ));
        return;

      case AddonType.epg:
        if (!silent) {
          messenger.showSnackBar(SnackBar(
            content: Text('Add-on "${addon.name}" instalado.'),
          ));
        }
        return;

      case AddonType.playlist:
        await m3u.upsertFromAddon(addon);
        final refreshed = await m3u.refreshPlaylist('addon:${addon.id}');
        if (silent) return;

        final pl = refreshed ?? m3u.playlistById('addon:${addon.id}');
        final ok = pl != null && pl.channelCount > 0 && pl.lastError == null;
        messenger.showSnackBar(SnackBar(
          backgroundColor: ok ? null : const Color(0xFF7A2E2E),
          content: Text(
            ok
                ? '"${addon.name}" instalado: ${pl.channelCount} canais carregados.'
                : '"${addon.name}" instalado, mas a lista falhou: '
                    '${pl?.lastError ?? m3u.lastError ?? "sem canais"}.',
            style: const TextStyle(fontSize: 12.5),
          ),
        ));
        return;
    }
  }
}

/// Analisa o zip do add-on Kodi procurando listas reproduzíveis (M3U,
/// Xtream, EPG) — inclusive dentro de camadas ofuscadas — e oferece a
/// importação para o Gerenciador de M3U. Para scrapers puros, explica
/// com transparência que o conteúdo roda apenas dentro do Kodi.
Future<void> analyzeKodiAddonContent(BuildContext context, Addon addon) async {
  final messenger = ScaffoldMessenger.of(context);

  // Progresso
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: const Text('Analisando add-on…'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 14),
          Text(
            'Baixando e analisando o zip de "${addon.name}".\n'
            'Tentando desofuscar camadas de código…',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, color: Colors.white60),
          ),
        ],
      ),
    ),
  );

  final analyzer = KodiAddonAnalyzer();
  final report = await analyzer.analyze(addon);
  analyzer.dispose();

  if (!context.mounted) return;
  Navigator.of(context, rootNavigator: true).pop(); // fecha progresso

  await showDialog<void>(
    context: context,
    builder: (ctx) => _AnalysisReportDialog(report: report, addon: addon),
  );

  if (report.hasPlaylists) {
    messenger.showSnackBar(SnackBar(
      content: Text(
          '${report.m3uUrls.length + report.xtreamUrls.length} lista(s) '
          'encontrada(s) — adicione pelo diálogo.'),
    ));
  }
}

class _AnalysisReportDialog extends StatelessWidget {
  final KodiContentReport report;
  final Addon addon;

  const _AnalysisReportDialog({required this.report, required this.addon});

  @override
  Widget build(BuildContext context) {
    final m3u = context.read<M3uPlaylistProvider>();
    final messenger = ScaffoldMessenger.of(context);

    return AlertDialog(
      title: Text('Conteúdo de "${addon.name}"'),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView(
          shrinkWrap: true,
          children: [
            if (!report.ok)
              Text('Falha: ${report.error}',
                  style: const TextStyle(color: Colors.redAccent, fontSize: 12.5))
            else ...[
              Text(
                '${report.filesScanned} arquivo(s) analisado(s) • '
                '${report.layersDecoded} camada(s) de ofuscação decodificada(s)',
                style: const TextStyle(fontSize: 11.5, color: Colors.white38),
              ),
              const SizedBox(height: 10),
              if (report.settings != null && report.settings!.hasEditable)
                Card(
                  color: Colors.deepPurple.withOpacity(0.12),
                  child: ListTile(
                    leading: const Icon(Icons.tune_rounded,
                        color: Colors.deepPurpleAccent),
                    title: const Text('Configurar add-on',
                        style: TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.bold)),
                    subtitle: const Text(
                        'Credenciais/lista do settings.xml → importa M3U',
                        style: TextStyle(fontSize: 11, color: Colors.white38)),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () async {
                      final saved = await context
                          .read<AddonProvider>()
                          .getAddonSettings(addon.id);
                      if (!context.mounted) return;
                      final values = await Navigator.push<Map<String, String>>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => KodiSettingsPage(
                            addonName: addon.name,
                            template: report.settings!,
                            initialValues: saved,
                          ),
                        ),
                      );
                      if (values == null || !context.mounted) return;
                      await context
                          .read<AddonProvider>()
                          .saveAddonSettings(addon.id, values);
                      final detection = findXtreamCandidates(
                          values, report.settings!.fields);
                      if (!context.mounted) return;
                      if (detection.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            backgroundColor: Color(0xFF7A2E2E),
                            content: Text(
                                'Não encontrei servidor/usuário/senha nos campos preenchidos.'),
                          ),
                        );
                        return;
                      }
                      await showDialog<void>(
                        context: context,
                        builder: (_) => _XtreamImportDialog(
                            addon: addon, detection: detection),
                      );
                    },
                  ),
              ),
              const SizedBox(height: 10),
              if (report.hasPlaylists) ...[
                const Text(
                  'Listas reproduzíveis encontradas:',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                for (final url in report.m3uUrls.take(10))
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.playlist_play_rounded, color: Colors.tealAccent),
                    title: Text('Lista M3U', style: const TextStyle(fontSize: 13)),
                    subtitle: Text(url.toString(), maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 10.5, color: Colors.white38)),
                    trailing: FilledButton.tonal(
                      onPressed: () async {
                        final pl = await m3u.addPlaylist(
                            name: addon.name, url: url.toString());
                        messenger.showSnackBar(SnackBar(
                          content: Text(pl != null && pl.channelCount > 0
                              ? 'Lista adicionada: ${pl.channelCount} canais!'
                              : (m3u.lastError ?? 'Lista adicionada, mas sem canais.')),
                        ));
                      },
                      child: const Text('Adicionar'),
                    ),
                  ),
                for (final url in report.xtreamUrls.take(6))
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.dns_rounded, color: Colors.lightBlueAccent),
                    title: Text('Endpoint Xtream', style: const TextStyle(fontSize: 13)),
                    subtitle: Text(url.toString(), maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 10.5, color: Colors.white38)),
                    trailing: FilledButton.tonal(
                      onPressed: () async {
                        final pl = await m3u.addPlaylist(
                            name: '${addon.name} (Xtream)', url: url.toString());
                        messenger.showSnackBar(SnackBar(
                          content: Text(pl != null && pl.channelCount > 0
                              ? 'Lista adicionada: ${pl.channelCount} canais!'
                              : (m3u.lastError ?? 'Sem canais — endpoint pode exigir login.')),
                        ));
                      },
                      child: const Text('Adicionar'),
                    ),
                  ),
                for (final url in report.epgUrls.take(4))
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.calendar_month_rounded, color: Colors.lightGreen),
                    title: Text('EPG XMLTV', style: const TextStyle(fontSize: 13)),
                    subtitle: Text(url.toString(), maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 10.5, color: Colors.white38)),
                    trailing: const Icon(Icons.info_outline, size: 16, color: Colors.white24),
                  ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.deepOrange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.deepOrange.withOpacity(0.35)),
                  ),
                  child: const Text(
                    'Este add-on NÃO contém lista M3U/EPG embutida. Ele é um '
                    'scraper em Python ofuscado que navega sites e resolve links '
                    'em tempo de execução — esse tipo de conteúdo roda somente '
                    'dentro do Kodi.\n\n'
                    'No PeerattV, o caminho reproduzível continua sendo: fontes '
                    'M3U (Gerenciador) e os repositórios que distribuem listas.',
                    style: TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                ),
                if (report.sourceSites.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  const Text('Fontes que o add-on consulta (informativo):',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  for (final site in report.sourceSites.take(8))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 1),
                      child: Text('• $site',
                          style: const TextStyle(fontSize: 11, color: Colors.white38)),
                    ),
                ],
              ],
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar')),
      ],
    );
  }
}


/// Roda a análise (download do zip + parse) com diálogo de progresso.
Future<KodiContentReport?> _runKodiAnalysis(BuildContext context, Addon addon) async {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: const Text('Analisando add-on…'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 14),
          Text(
            'Baixando e analisando o zip de "${addon.name}"…',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, color: Colors.white60),
          ),
        ],
      ),
    ),
  );

  final analyzer = KodiAddonAnalyzer();
  try {
    return await analyzer.analyze(addon);
  } finally {
    analyzer.dispose();
    if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
  }
}

/// Fluxo "Configurar add-on": análise → página de settings → detecção
/// Xtream → diálogo de importação (M3U + EPG).
Future<void> _configureKodiAddon(BuildContext context, Addon addon) async {
  final provider = context.read<AddonProvider>();
  final messenger = ScaffoldMessenger.of(context);

  final report = await _runKodiAnalysis(context, addon);
  if (!context.mounted) return;

  final template = report?.settings;
  if (report == null || template == null || !template.hasEditable) {
    messenger.showSnackBar(const SnackBar(
      content:
          Text('Este add-on não expõe campos configuráveis no settings.xml.'),
    ));
    return;
  }

  final initial = await provider.getAddonSettings(addon.id);
  if (!context.mounted) return;

  final values = await Navigator.push<Map<String, String>>(
    context,
    MaterialPageRoute(
      builder: (_) => KodiSettingsPage(
        addonName: addon.name,
        template: template,
        initialValues: initial,
      ),
    ),
  );
  if (values == null || !context.mounted) return;

  await provider.saveAddonSettings(addon.id, values);

  final detection = findXtreamCandidates(values, template.fields);
  if (detection.isEmpty) {
    messenger.showSnackBar(const SnackBar(
      backgroundColor: Color(0xFF7A2E2E),
      content: Text(
          'Não encontrei servidor/usuário/senha nos campos preenchidos. '
          'Verifique os valores e tente novamente.'),
    ));
    return;
  }

  await showDialog<void>(
    context: context,
    builder: (_) => _XtreamImportDialog(addon: addon, detection: detection),
  );
}

/// Diálogo com os candidatos Xtream detectados e botões de importação.
class _XtreamImportDialog extends StatelessWidget {
  final Addon addon;
  final XtreamDetection detection;

  const _XtreamImportDialog({required this.addon, required this.detection});

  @override
  Widget build(BuildContext context) {
    final m3u = context.read<M3uPlaylistProvider>();
    final messenger = ScaffoldMessenger.of(context);

    Future<void> add(String url, {String? epgUrl}) async {
      final playlist = await m3u.addPlaylist(
        name: addon.name,
        url: url,
        epgUrl: epgUrl,
      );
      messenger.showSnackBar(SnackBar(
        content: Text(playlist != null && playlist.channelCount > 0
            ? 'Lista adicionada: ${playlist.channelCount} canais carregados!'
            : (m3u.lastError ?? 'Lista adicionada, mas sem canais.')),
      ));
      if (context.mounted) Navigator.pop(context);
    }

    return AlertDialog(
      title: const Text('Importar lista do add-on'),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView(
          shrinkWrap: true,
          children: [
            const Text(
              'Credenciais Xtream detectadas nas configurações:',
              style: TextStyle(fontSize: 12.5, color: Colors.white54),
            ),
            const SizedBox(height: 8),
            for (final c in detection.candidates.take(5))
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.base,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 13)),
                      Text('usuário: ${c.username}',
                          style: const TextStyle(
                              fontSize: 11, color: Colors.white38)),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.tealAccent,
                          foregroundColor: Colors.black,
                        ),
                        icon: const Icon(Icons.playlist_add_rounded, size: 18),
                        label: const Text('Adicionar lista + EPG',
                            overflow: TextOverflow.ellipsis),
                        onPressed: () => add(c.m3uUrl(), epgUrl: c.epgUrl()),
                      ),
                    ],
                  ),
                ),
              ),
            if (detection.directUrls.isNotEmpty) ...[
              const SizedBox(height: 6),
              const Text('URLs de lista prontas no add-on:',
                  style: TextStyle(fontSize: 12.5, color: Colors.white54)),
              for (final url in detection.directUrls.take(5))
                Card(
                  child: ListTile(
                    dense: true,
                    title: const Text('Adicionar',
                        style: TextStyle(fontSize: 13)),
                    subtitle: Text(url.toString(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 10.5)),
                    trailing: const Icon(Icons.add_circle_outline_rounded,
                        color: Colors.tealAccent),
                    onTap: () => add(url.toString()),
                  ),
                ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fechar')),
      ],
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
              EmptyStateWidget(
                icon: Icons.extension_rounded,
                iconColor: const Color(0xFFEF6C00),
                title: 'Nenhum add-on instalado',
                message: 'Instale do Catálogo em 1 toque (Vikings, iptv-org…) '
                    'ou adicione um repositório no estilo Kodi.',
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
            if (addon.type == AddonType.kodi)
              IconButton(
                tooltip: 'Analisar conteúdo (procurar listas)',
                icon: const Icon(Icons.travel_explore_rounded,
                    color: Colors.lightBlueAccent, size: 22),
                onPressed: () => analyzeKodiAddonContent(context, addon),
              ),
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
                  case 'configure':
                    await _configureKodiAddon(context, addon);
                    break;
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
                      addon.type == AddonType.repository
                          ? 'A fonte do repositório também será removida da '
                              'aba Repositórios.'
                          : 'A lista M3U correspondente também será removida.',
                    );
                    if (confirmed == true) {
                      await provider.uninstallAddon(addon.id);
                      if (addon.type == AddonType.playlist) {
                        await m3uProvider.removeAddonPlaylist(addon.id);
                      }
                      if (addon.type == AddonType.repository) {
                        final infoUrl = addon.repoInfoUrl ?? addon.url;
                        await provider.removeRepo(
                            M3uServiceHelper.repoIdFromUrl(infoUrl));
                      }
                    }
                    break;
                }
              },
              itemBuilder: (_) => [
                if (addon.type == AddonType.kodi)
                  const PopupMenuItem(
                    value: 'configure',
                    child: Text('Configurar add-on (credenciais/lista)'),
                  ),
                if (addon.type == AddonType.playlist)
                  const PopupMenuItem(value: 'refresh', child: Text('Atualizar lista')),
                const PopupMenuItem(value: 'details', child: Text('Detalhes')),
                const PopupMenuItem(value: 'uninstall', child: Text('Desinstalar')),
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
    final catalog = AddonService.catalog;

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: catalog.length,
      itemBuilder: (context, index) {
        final entry = catalog[index];
        final installed = context.watch<AddonProvider>().isInstalled(entry.id);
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
    final oled = context.watch<SettingsProvider>().oledEnabled;
    return NeuBox(
      oled: oled,
      padding: EdgeInsets.zero,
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
            : NeuPressable(
                oled: context.watch<SettingsProvider>().oledEnabled,
                accentBorder: NeuTheme.accent.withOpacity(0.6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                onTap: () => _install(context),
                child: const Text(
                  'Instalar',
                  style: TextStyle(
                      color: Colors.deepOrangeAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5),
                ),
              ),
      ),
    );
  }

  Future<void> _install(BuildContext context) async {
    // Presets oficiais (iptv-org): playlist direta, sem descoberta.
    if (!entry.community && entry.presetUrl != null) {
      await AddonInstaller.install(context, entry.toAddon());
      return;
    }

    // Comunitários (Vikings, KelTec, repo próprio): valida a URL baixando o
    // repositório — addons.xml Kodi (com seletor de add-ons), manifest JSON
    // ou arquivo M3U direto.
    final provider = context.read<AddonProvider>();
    var url = entry.presetUrl ?? '';
    while (true) {
      if (url.isEmpty) {
        if (!context.mounted) return;
        final input = await _askUrl(context, initial: url);
        if (input == null || input.trim().isEmpty) return;
        url = input.trim();
      }

      if (!context.mounted) return;
      final addons = await provider.addRepo(url, name: entry.name);

      if (addons.isEmpty) {
        if (!context.mounted) return;
        final retry = await _showInstallError(
          context,
          provider.lastError ?? 'Não foi possível ler o repositório.',
        );
        if (retry != true) return;
        url = ''; // pede outra URL
        continue;
      }

      if (!context.mounted) return;
      final chosen =
          addons.length == 1 ? addons : await _pickAddons(context, addons);
      if (chosen == null || chosen.isEmpty) return;
      for (final a in chosen) {
        if (!context.mounted) return;
        await AddonInstaller.install(context, a);
      }
      return;
    }
  }

  Future<String?> _askUrl(BuildContext context, {String initial = ''}) {
    final controller = TextEditingController(text: initial);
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
                helperText: 'addons.json, arquivo .m3u ou link do GitHub '
                    '(github.com/blob é convertido para raw)',
                helperMaxLines: 2,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
  }

  Future<bool> _showInstallError(BuildContext context, String error) async {
    final result = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Não foi possível instalar'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(error, style: const TextStyle(fontSize: 12.5, color: Colors.redAccent)),
                const SizedBox(height: 10),
                const Text(
                  'Dicas:\n'
                  '• Use o link "raw" do arquivo no GitHub '
                  '(o app converte links github.com/blob automaticamente);\n'
                  '• Aceita manifest JSON ("addons") ou arquivo .m3u direto;\n'
                  '• Teste a URL no navegador: ela deve baixar texto puro.',
                  style: TextStyle(fontSize: 12, color: Colors.white60),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Tentar outra URL'),
              ),
            ],
          ),
        );
    return result ?? false;
  }

  Future<List<Addon>?> _pickAddons(BuildContext context, List<Addon> addons) {
    final selected = <String, bool>{
      for (final a in addons) a.id: a.type == AddonType.playlist,
    };
    return showDialog<List<Addon>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Conteúdo do repositório'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 420),
            child: SizedBox(
              width: double.maxFinite,
              child: ListView(
              children: [
                for (final a in addons)
                  CheckboxListTile(
                    value: selected[a.id] ?? false,
                    controlAffinity: ListTileControlAffinity.leading,
                    dense: true,
                    title: Text(
                      a.name,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      a.typeLabel +
                          (a.description != null && a.description!.isNotEmpty
                              ? ' • ${a.description}'
                              : ''),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11),
                    ),
                    onChanged: (v) => setState(() => selected[a.id] = v ?? false),
                  ),
              ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () => Navigator.pop(
                ctx,
                addons.where((a) => selected[a.id] == true).toList(),
              ),
              child: const Text('Instalar selecionados'),
            ),
          ],
        ),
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
          child: NeuBox(
            oled: context.watch<SettingsProvider>().oledEnabled,
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                const EmbossedIcon(
                    icon: Icons.info_outline_rounded,
                    oled: false,
                    size: 18,
                    color: NeuTheme.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Repositórios no estilo Kodi: informe a URL de um manifest '
                    '(addons.json) ou de um arquivo M3U e instale o conteúdo.',
                    style: const TextStyle(
                        fontSize: 12, color: NeuTheme.textSecondary),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: SizedBox(
            width: double.infinity,
            child: NeuPressable(
              oled: context.watch<SettingsProvider>().oledEnabled,
              accentBorder: NeuTheme.accent,
              padding: const EdgeInsets.symmetric(vertical: 13),
              onTap: provider.busy ? null : () => _addRepo(context),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (provider.busy)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: NeuTheme.accent),
                    )
                  else
                    const Icon(Icons.add_link_rounded,
                        color: NeuTheme.accent),
                  const SizedBox(width: 10),
                  Text(
                    provider.busy
                        ? 'Baixando repositório…'
                        : 'Adicionar repositório',
                    style: const TextStyle(
                        color: NeuTheme.accent,
                        fontWeight: FontWeight.bold),
                  ),
                ],
              ),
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
                    return _RepoCard(repo: repos[index]);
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
              '(com "repository" e "addons") ou um arquivo .m3u direto. '
              'Links github.com/blob são convertidos para raw.',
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

/// Card de um repositório: mostra o conteúdo (add-ons) com instalação por
/// item, além de atualizar/remover o repo.
class _RepoCard extends StatelessWidget {
  final AddonRepo repo;

  const _RepoCard({required this.repo});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AddonProvider>();
    final m3uProvider = context.read<M3uPlaylistProvider>();
    final addons = provider.addonsForRepo(repo.id);
    final installedIds = provider.installed.map((a) => a.id).toSet();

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
                  tooltip: 'Atualizar conteúdo',
                  icon: provider.busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync, color: Colors.white70, size: 20),
                  onPressed: provider.busy
                      ? null
                      : () async {
                          final messenger = ScaffoldMessenger.of(context);
                          final found = await provider.refreshRepo(repo.id);
                          messenger.showSnackBar(SnackBar(
                            content: Text(found.isEmpty
                                ? (provider.lastError ?? 'Nenhum add-on encontrado.')
                                : '${found.length} add-on(s) disponível(is).'),
                          ));
                        },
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
                          .addonsForRepo(repo.id)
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
              addons.isEmpty
                  ? 'Conteúdo não carregado'
                  : '${addons.length} add-on(s) disponível(is) • '
                      '${installedIds.intersection(addons.map((a) => a.id).toSet()).length} instalado(s)',
              style: const TextStyle(fontSize: 11, color: Colors.white54),
            ),
            const SizedBox(height: 4),
            if (addons.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: TextButton.icon(
                  icon: const Icon(Icons.download_rounded, size: 18),
                  label: const Text('Carregar conteúdo do repositório'),
                  onPressed: provider.busy
                      ? null
                      : () async {
                          final messenger = ScaffoldMessenger.of(context);
                          final found = await provider.refreshRepo(repo.id);
                          messenger.showSnackBar(SnackBar(
                            content: Text(found.isEmpty
                                ? (provider.lastError ?? 'Nenhum add-on encontrado.')
                                : '${found.length} add-on(s) disponível(is).'),
                          ));
                        },
                ),
              )
            else
              Column(
                children: [
                  for (final addon in addons)
                    ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.only(right: 4),
                      leading: Icon(
                        addon.type == AddonType.epg
                            ? Icons.calendar_month_rounded
                            : Icons.playlist_play_rounded,
                        color: addon.type == AddonType.epg
                            ? Colors.tealAccent
                            : Colors.deepOrangeAccent,
                        size: 22,
                      ),
                      title: Text(
                        addon.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13.5, color: Colors.white),
                      ),
                      subtitle: Text(
                        addon.typeLabel +
                            (addon.description != null && addon.description!.isNotEmpty
                                ? ' • ${addon.description}'
                                : ''),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 10.5, color: Colors.white38),
                      ),
                      trailing: installedIds.contains(addon.id)
                          ? const Icon(Icons.check_circle, color: Colors.tealAccent, size: 20)
                          : NeuPressable(
                              oled: context.watch<SettingsProvider>().oledEnabled,
                              accentBorder: NeuTheme.accent.withOpacity(0.6),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 7),
                              onTap: () =>
                                  AddonInstaller.install(context, addon),
                              child: const Text('Instalar',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.deepOrangeAccent,
                                      fontWeight: FontWeight.bold)),
                            ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
