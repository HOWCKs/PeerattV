/// Suporte a repositórios **nativos do Kodi** (`addons.xml`).
///
/// Formato (idêntico ao usado por xbmc/repo-plugins, repo-scripts,
/// repo-resources, repo-scrapers e por repositórios como o Vikings):
///
/// ```xml
/// <addons>
///   <addon id="repository.vikings" name="Vikings Repo" version="1.0"
///          provider-name="Vikings">
///     <extension point="xbmc.addon.repository" name="Vikings Repository">
///       <dir minversion="18.9.1">
///         <info compressed="false">https://.../matrix/addons.xml</info>
///         <checksum>https://.../matrix/addons.xml.md5</checksum>
///         <datadir zip="true">https://.../matrix/</datadir>
///       </dir>
///     </extension>
///   </addon>
///   <addon id="plugin.video.x" name="X" version="1.0.0"
///          provider-name="Autor">
///     <requires><import addon="xbmc.python" version="3.0.0"/></requires>
///     <extension point="xbmc.python.pluginsource" library="default.py">
///       <provides>video</provides>
///     </extension>
///     <extension point="xbmc.addon.metadata">
///       <summary lang="pt_br">...</summary>
///       <description lang="pt_br">...</description>
///       <platform>all</platform>
///       <source>https://github.com/...</source>
///       <assets><icon>icon.png</icon></assets>
///     </extension>
///   </addon>
/// </addons>
/// ```
library;

import 'package:xml/xml.dart';

import '../models/addon.dart';
import 'm3u_channel.dart';

class KodiRepoService {
  /// Classifica um add-on Kodi pelo id/extension points.
  static AddonType classify({
    required String id,
    required bool hasRepositoryExtension,
  }) {
    if (hasRepositoryExtension || id.toLowerCase().startsWith('repository.')) {
      return AddonType.repository;
    }
    const kodiPrefixes = [
      'plugin.',
      'script.',
      'service.',
      'metadata.',
      'context.',
      'resource.',
      'skin.',
      'inputstream.',
      'vfs.',
      'xbmc.',
    ];
    final lower = id.toLowerCase();
    for (final p in kodiPrefixes) {
      if (lower.startsWith(p)) return AddonType.kodi;
    }
    return AddonType.kodi;
  }

  /// Remove BBCode do Kodi (`[B]`, `[COLOR white]`, `[CR]`, `[I]`...).
  static String stripBbCode(String input) {
    var s = input.replaceAllMapped(
        RegExp(r'\[/?[A-Za-z][^\]]*\]'), (_) => '');
    s = s.replaceAll(RegExp(r'[\n\r\t]'), ' ').trim();
    return s;
  }

  /// Lista de URLs candidatas para um "endereço de fonte" informado pelo
  /// usuário (igual ao File Manager do Kodi). Tenta paths comuns de
  /// repositórios hospedados (GitHub Pages, mirrors e raw do GitHub).
  static List<String> sourceCandidates(String input) {
    final base = M3uServiceHelper.normalizeUrl(input.trim());
    if (base.isEmpty) return const [];
    final trimmed = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
    final lower = trimmed.toLowerCase();

    // URL direta de manifest — nada a descobrir.
    if (lower.endsWith('.xml') || lower.endsWith('.xml.gz')) {
      return [trimmed];
    }

    final candidates = <String>[
      '$trimmed/addons.xml',
      '$trimmed/addons.xml.gz',
      // Versões do Kodi por codinome (padrão de builds como Vikings).
      '$trimmed/matrix/addons.xml',
      '$trimmed/nexus/addons.xml',
      '$trimmed/omega/addons.xml',
      '$trimmed/leia/addons.xml',
      '$trimmed/repo/addons.xml',
      '$trimmed/zips/addons.xml',
    ];

    // Fonte no GitHub (página do repositório): tenta o raw da branch default.
    final uri = Uri.tryParse(trimmed);
    if (uri != null &&
        (uri.host.toLowerCase() == 'github.com' ||
            uri.host.toLowerCase() == 'www.github.com')) {
      final seg = uri.pathSegments;
      if (seg.length >= 2) {
        candidates.insert(0,
            'https://raw.githubusercontent.com/${seg[0]}/${seg[1]}/HEAD/addons.xml');
        candidates.insert(1,
            'https://raw.githubusercontent.com/${seg[0]}/${seg[1]}/HEAD/matrix/addons.xml');
      }
    }
    return candidates;
  }

  /// Faz o parse completo de um `addons.xml`.
  ///
  /// [xmlUrl] é a URL de onde o arquivo veio — usada para resolver caminhos
  /// relativos (ícones, info, datadir).
  static KodiRepoParseResult parseAddonsXml(
    String xmlText, {
    required String xmlUrl,
  }) {
    final doc = XmlDocument.parse(xmlText);
    final baseDir = xmlUrl.contains('/')
        ? xmlUrl.substring(0, xmlUrl.lastIndexOf('/') + 1)
        : xmlUrl;

    final addons = <Addon>[];
    String? repoName;
    String? repoAuthor;
    String? repoVersion;

    for (final node in doc.findAllElements('addon')) {
      final id = node.getAttribute('id')?.trim() ?? '';
      if (id.isEmpty) continue;

      final rawName = node.getAttribute('name')?.trim() ?? id;
      final name = stripBbCode(rawName).isEmpty ? id : stripBbCode(rawName);
      final version = node.getAttribute('version')?.trim();
      final provider = node.getAttribute('provider-name')?.trim();

      String? provides;
      String? summary;
      String? description;
      String? platform;
      String? sourceUrl;
      String? iconRaw;
      String? fanartRaw;

      String? repoInfo;
      String? repoChecksum;
      String? repoDatadir;

      final dependencies = <String>[];

      for (final el in node.childElements) {
        switch (el.name.local) {
          case 'requires':
            for (final imp in el.findElements('import')) {
              final depId = imp.getAttribute('addon')?.trim();
              if (depId == null || depId.isEmpty) continue;
              final depVer = imp.getAttribute('version')?.trim();
              dependencies
                  .add(depVer == null || depVer.isEmpty ? depId : '$depId $depVer');
            }
            break;
          case 'backwards-compatibility':
            break;
          case 'extension':
            _parseExtension(
              el,
              baseDir: baseDir,
              provides: (v) => provides ??= v,
              summary: (v) => summary ??= v,
              description: (v) => description ??= v,
              platform: (v) => platform ??= v,
              sourceUrl: (v) => sourceUrl ??= v,
              icon: (v) => iconRaw ??= v,
              fanart: (v) => fanartRaw ??= v,
              repoInfo: (v) => repoInfo ??= v,
              repoChecksum: (v) => repoChecksum ??= v,
              repoDatadir: (v) => repoDatadir ??= v,
            );
            break;
        }
      }

      final type = classify(
        id: id,
        hasRepositoryExtension: repoInfo != null || repoDatadir != null,
      );

      // Ícone: assets costumam ser relativos (icon.png). Nos mirrors Kodi os
      // assets ficam em {datadir}{id}/icon.png; em páginas hospedadas, no
      // diretório do addons.xml.
      String? iconUrl;
      final icon = iconRaw?.trim();
      if (icon != null && icon.isNotEmpty) {
        if (icon.startsWith('http://') || icon.startsWith('https://')) {
          iconUrl = icon;
        } else {
          final dir = (repoDatadir ?? baseDir);
          iconUrl = dir.endsWith('/') ? '$dir$id/$icon' : '$dir/$id/$icon';
        }
      }

      addons.add(Addon(
        id: id,
        name: name,
        type: type,
        url: repoInfo ?? repoDatadir ?? xmlUrl,
        iconUrl: iconUrl,
        description: (description != null && stripBbCode(description).isNotEmpty)
            ? stripBbCode(description)
            : (summary != null ? stripBbCode(summary) : null),
        author: provider,
        version: version,
        repoId: 'kodi:${Uri.parse(xmlUrl).host}',
        repoName: repoName ?? Uri.parse(xmlUrl).host,
        enabled: true,
        installedAt: DateTime.now(),
        provides: provides,
        dependencies: dependencies,
        repoInfoUrl: repoInfo,
        repoDataDir: repoDatadir,
        repoChecksumUrl: repoChecksum,
        sourceUrl: sourceUrl,
      ));

      // O primeiro add-on repository nomeia o repositório como um todo.
      if (repoName == null && type == AddonType.repository) {
        repoName = name;
        repoAuthor = provider;
        repoVersion = version;
      }
    }

    if (repoName == null) {
      final uri = Uri.tryParse(xmlUrl);
      repoName = uri?.pathSegments.isNotEmpty == true
          ? uri!.pathSegments.where((s) => s.isNotEmpty).last
          : uri?.host ?? 'Repositório Kodi';
    }

    return KodiRepoParseResult(
      addons: addons,
      repoName: stripBbCode(repoName),
      repoAuthor: repoAuthor,
      repoVersion: repoVersion,
    );
  }

  static void _parseExtension(
    XmlElement ext, {
    required String baseDir,
    required void Function(String) provides,
    required void Function(String) summary,
    required void Function(String) description,
    required void Function(String) platform,
    required void Function(String) sourceUrl,
    required void Function(String) icon,
    required void Function(String) fanart,
    required void Function(String) repoInfo,
    required void Function(String) repoChecksum,
    required void Function(String) repoDatadir,
  }) {
    final point = (ext.getAttribute('point') ?? '').trim();

    if (point == 'xbmc.addon.repository') {
      // Pode haver <info>/<checksum>/<datadir> diretos OU dentro de <dir
      // minversion/maxversion>. Preferimos o <dir> mais novo (maior
      // minversion) — comportamento de um Kodi atual.
      final dirs = ext.findElements('dir').toList();
      if (dirs.isEmpty) {
        final info = _textOf(ext, 'info');
        if (info != null) repoInfo(info);
        final checksum = _textOf(ext, 'checksum');
        if (checksum != null) repoChecksum(checksum);
        final datadir = _textOf(ext, 'datadir');
        if (datadir != null) repoDatadir(datadir);
      } else {
        dirs.sort((a, b) {
          final av = _versionKey(a.getAttribute('minversion') ?? '0');
          final bv = _versionKey(b.getAttribute('minversion') ?? '0');
          return bv.compareTo(av); // maior minversion primeiro
        });
        final chosen = dirs.first;
        final info = _textOf(chosen, 'info');
        if (info != null) repoInfo(info);
        final checksum = _textOf(chosen, 'checksum');
        if (checksum != null) repoChecksum(checksum);
        final datadir = _textOf(chosen, 'datadir');
        if (datadir != null) repoDatadir(datadir);
      }
      return;
    }

    if (point == 'xbmc.addon.metadata' || point == 'kodi.addon.metadata') {
      final platformEl = _textOf(ext, 'platform');
      if (platformEl != null) platform(platformEl);
      final source = _textOf(ext, 'source');
      if (source != null) sourceUrl(source);

      final assets = ext.findElements('assets').toList();
      for (final assetsEl in assets) {
        final iconV = _textOf(assetsEl, 'icon');
        if (iconV != null) icon(iconV);
        final fanartV = _textOf(assetsEl, 'fanart');
        if (fanartV != null) fanart(fanartV);
      }

      final summaryV = _pickLocalized(ext, 'summary');
      if (summaryV != null) summary(summaryV);
      final descV = _pickLocalized(ext, 'description');
      if (descV != null) description(descV);
      return;
    }

    // Fontes de conteúdo: pluginsource/script/service/etc.
    final providesEl = _textOf(ext, 'provides');
    if (providesEl != null) {
      provides(providesEl);
    } else if (point.startsWith('xbmc.python.pluginsource') ||
        point.startsWith('xbmc.service')) {
      provides(point.contains('pluginsource') ? 'video' : 'service');
    }
  }

  /// Escolhe o texto do elemento priorizando idioma pt_br → pt → en →
  /// qualquer um.
  static String? _pickLocalized(XmlElement parent, String name) {
    final all = parent.findElements(name).toList();
    if (all.isEmpty) return null;
    String? textOf(XmlElement e) {
      final t = e.innerText.trim();
      return t.isEmpty ? null : t;
    }

    for (final want in ['pt_br', 'pt-br', 'pt_br'.toLowerCase(), 'pt']) {
      for (final e in all) {
        final lang = (e.getAttribute('lang') ?? '').toLowerCase();
        if (lang == want) {
          final t = textOf(e);
          if (t != null) return t;
        }
      }
    }
    for (final e in all) {
      final lang = (e.getAttribute('lang') ?? '').toLowerCase();
      if (lang == 'en') {
        final t = textOf(e);
        if (t != null) return t;
      }
    }
    for (final e in all) {
      final t = textOf(e);
      if (t != null) return t;
    }
    return null;
  }

  static String? _textOf(XmlElement parent, String name) {
    for (final e in parent.findElements(name)) {
      final t = e.innerText.trim();
      if (t.isNotEmpty) return t;
    }
    return null;
  }

  /// Chave numérica para comparar versões Kodi ("16.0.0" < "18.9.1").
  static num _versionKey(String version) {
    final parts = version.split(RegExp(r'[.\-+]')).take(4);
    var key = 0.0;
    var factor = 1000000.0;
    for (final p in parts) {
      final v = int.tryParse(p) ?? 0;
      key += v * factor;
      factor /= 100;
    }
    return key;
  }
}

class KodiRepoParseResult {
  final List<Addon> addons;
  final String repoName;
  final String? repoAuthor;
  final String? repoVersion;

  const KodiRepoParseResult({
    required this.addons,
    required this.repoName,
    this.repoAuthor,
    this.repoVersion,
  });
}

/// Helpers compartilhados (evita dependência circular com M3uService).
class M3uServiceHelper {
  static String normalizeUrl(String url) {
    final trimmed = url.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return trimmed;
    }
    final host = uri.host.toLowerCase();
    if (host == 'github.com' || host == 'www.github.com') {
      final seg = uri.pathSegments;
      if (seg.length >= 5 && (seg[2] == 'blob' || seg[2] == 'raw')) {
        final rest = seg.sublist(3).join('/');
        return 'https://raw.githubusercontent.com/${seg[0]}/${seg[1]}/$rest';
      }
    }
    return trimmed;
  }

  static String repoIdFromUrl(String url) =>
      'repo-${M3uChannel.stableHash(url.trim()).toRadixString(36)}';
}
