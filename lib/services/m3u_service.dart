/// Serviço de download de playlists M3U e manifests de add-ons.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'dart:io' show GZipCodec;

import '../models/addon.dart';
import '../models/m3u_channel.dart';
import 'kodi_repo_service.dart';
import 'm3u_isolate_parser.dart';
import 'm3u_parser_service.dart';

class M3uFetchResult {
  final bool ok;
  final String? error;
  final M3uParseResult? parsed;
  final int? statusCode;

  const M3uFetchResult({required this.ok, this.error, this.parsed, this.statusCode});
}

/// Resultado do download de um repositório/manifest de add-ons.
class AddonManifestResult {
  final bool ok;
  final String? error;
  final AddonRepo? repo;
  final List<Addon> addons;

  const AddonManifestResult({
    required this.ok,
    this.error,
    this.repo,
    this.addons = const [],
  });
}

class M3uService {
  static const Duration _timeout = Duration(seconds: 30);

  final http.Client _client;

  M3uService({http.Client? client}) : _client = client ?? http.Client();

  /// Normaliza URLs comuns antes do download (delega ao helper compartilhado
  /// com o parser Kodi): links `github.com/blob|raw` viram raw.
  static String normalizeUrl(String url) => M3uServiceHelper.normalizeUrl(url);

  /// Baixa e faz o parse de uma playlist M3U.
  Future<M3uFetchResult> fetchPlaylist(
    String url, {
    required String playlistId,
    required String playlistName,
  }) async {
    final text = await _fetchText(url);
    if (!text.ok) {
      return M3uFetchResult(ok: false, error: text.error, statusCode: text.statusCode);
    }
    final body = text.body!;
    if (M3uParserService.looksLikeHtml(body)) {
      return const M3uFetchResult(
        ok: false,
        error: 'A URL retornou uma página HTML em vez de uma lista M3U.',
      );
    }
    if (!M3uParserService.looksLikeM3u(body)) {
      return const M3uFetchResult(
        ok: false,
        error: 'Conteúdo não reconhecido como lista M3U (#EXTM3U/#EXTINF ausente).',
      );
    }
    // Listas grandes: parse em isolate para não travar a UI.
    final parsed = await M3uIsolateParser.parse(
      body,
      playlistId: playlistId,
      playlistName: playlistName,
    );
    return M3uFetchResult(ok: true, parsed: parsed);
  }

  /// Baixa um repositório de add-ons. Aceita:
  /// - Manifest JSON formato PeerattV (ver README);
  /// - Um arquivo M3U direto (vira um add-on de playlist única).
  Future<AddonManifestResult> fetchRepo(String url, {String? fallbackName}) async {
    final text = await _fetchText(url);

    // Fonte "endereço" (ex.: https://vikingskoditeam.github.io): tenta os
    // paths padrão de repositórios Kodi hospedados — inclusive quando o
    // fetch direto falhou (404/HTML na raiz).
    final directLooksBad = !text.ok ||
        (text.body != null && M3uParserService.looksLikeHtml(text.body!));
    if (directLooksBad) {
      for (final candidate in KodiRepoService.sourceCandidates(url)) {
        if (candidate == normalizeUrl(url)) continue;
        final attempt = await _fetchText(candidate);
        if (!attempt.ok || attempt.body == null) continue;
        if (_looksLikeKodiAddonsXml(attempt.body!)) {
          return _kodiManifest(attempt.body!, candidate);
        }
      }
    }

    if (!text.ok) {
      return AddonManifestResult(ok: false, error: text.error);
    }
    final body = text.body!;

    // Repositório nativo Kodi (addons.xml)?
    if (_looksLikeKodiAddonsXml(body)) {
      return _kodiManifest(body, normalizeUrl(url));
    }

    if (M3uParserService.looksLikeHtml(body)) {
      return const AddonManifestResult(
        ok: false,
        error: 'A URL retornou HTML. Use o link "raw" do arquivo ou o '
            'endereço da fonte (pasta com addons.xml).',
      );
    }

    if (M3uParserService.looksLikeM3u(body)) {
      // Repositório de arquivo único: o próprio M3U é o add-on.
      final name = fallbackName ?? _guessNameFromUrl(url);
      final parsed = M3uParserService.parse(body, playlistId: 'repo-preview', playlistName: name);
      final repo = AddonRepo(
        id: M3uServiceHelper.repoIdFromUrl(url),
        name: name,
        url: url,
        author: null,
        version: '1.0.0',
        description: 'Repositório de lista única (M3U direto)',
        addedAt: DateTime.now(),
        lastRefresh: DateTime.now(),
      );
      final addon = Addon(
        id: 'addon-${M3uChannel.stableHash('$url|${parsed.channels.length}').toRadixString(36)}',
        name: name,
        type: AddonType.playlist,
        url: url,
        epgUrl: parsed.epgUrl,
        description: 'Lista M3U com ${parsed.channels.length} canais',
        repoId: repo.id,
        repoName: repo.name,
        version: '1.0.0',
        enabled: true,
        installedAt: DateTime.now(),
      );
      return AddonManifestResult(ok: true, repo: repo, addons: [addon]);
    }

    // JSON?
    try {
      final json = jsonDecode(body);
      if (json is Map<String, dynamic>) {
        return _manifestFromJson(json, url, fallbackName);
      }
    } catch (_) {
      return const AddonManifestResult(
        ok: false,
        error: 'Conteúdo não reconhecido (não é M3U nem manifest JSON).',
      );
    }
    return const AddonManifestResult(
      ok: false,
      error: 'Manifest JSON inválido (esperado um objeto).',
    );
  }

  static bool _looksLikeKodiAddonsXml(String body) {
    final t = body.trimLeft();
    if (!t.startsWith('<')) return false;
    return RegExp(r'<addons[\s>/]', caseSensitive: false).hasMatch(t.substring(0, t.length));
  }

  AddonManifestResult _kodiManifest(String body, String xmlUrl) {
    try {
      final parsed = KodiRepoService.parseAddonsXml(body, xmlUrl: xmlUrl);
      if (parsed.addons.isEmpty) {
        return const AddonManifestResult(
          ok: false,
          error: 'addons.xml sem add-ons válidos.',
        );
      }
      final repoId = M3uServiceHelper.repoIdFromUrl(xmlUrl);
      final repo = AddonRepo(
        id: repoId,
        name: parsed.repoName,
        url: xmlUrl,
        author: parsed.repoAuthor,
        version: parsed.repoVersion,
        description:
            'Repositório Kodi (addons.xml) com ${parsed.addons.length} add-on(s)',
        addedAt: DateTime.now(),
        lastRefresh: DateTime.now(),
      );
      return AddonManifestResult(ok: true, repo: repo, addons: parsed.addons);
    } catch (e) {
      return AddonManifestResult(ok: false, error: 'addons.xml inválido: $e');
    }
  }

  AddonManifestResult _manifestFromJson(
    Map<String, dynamic> json,
    String url,
    String? fallbackName,
  ) {
    final repoJson = json['repository'];
    String repoName = fallbackName ?? _guessNameFromUrl(url);
    String repoId = 'repo-${M3uChannel.stableHash(url).toRadixString(36)}';
    String? author;
    String? version;
    String? description;

    if (repoJson is Map<String, dynamic>) {
      repoName = (repoJson['name'] as String?) ?? repoName;
      repoId = (repoJson['id'] as String?) ?? repoId;
      author = repoJson['author'] as String?;
      version = repoJson['version'] as String?;
      description = repoJson['description'] as String?;
    }

    final addonsRaw = json['addons'];
    if (addonsRaw is! List || addonsRaw.isEmpty) {
      return AddonManifestResult(
        ok: false,
        error: 'Manifest sem a lista "addons" (ou vazia).',
        repo: AddonRepo(
          id: repoId,
          name: repoName,
          url: url,
          author: author,
          version: version,
          description: description,
          addedAt: DateTime.now(),
          lastRefresh: DateTime.now(),
        ),
      );
    }

    final addons = <Addon>[];
    for (final raw in addonsRaw) {
      if (raw is! Map<String, dynamic>) continue;
      final id = raw['id'] as String?;
      final name = raw['name'] as String?;
      final addonUrl = raw['url'] as String?;
      if (id == null || name == null || addonUrl == null) continue;
      addons.add(Addon(
        id: id,
        name: name,
        type: addonTypeFromString(raw['type'] as String?),
        url: addonUrl,
        epgUrl: raw['epg'] as String? ?? raw['epg_url'] as String?,
        iconUrl: raw['icon'] as String? ?? raw['icon_url'] as String?,
        description: raw['description'] as String?,
        author: raw['author'] as String? ?? author,
        version: raw['version'] as String? ?? version ?? '1.0.0',
        repoId: repoId,
        repoName: repoName,
        enabled: true,
        installedAt: DateTime.now(),
      ));
    }

    if (addons.isEmpty) {
      return const AddonManifestResult(ok: false, error: 'Nenhum add-on válido no manifest.');
    }

    return AddonManifestResult(
      ok: true,
      repo: AddonRepo(
        id: repoId,
        name: repoName,
        url: url,
        author: author,
        version: version,
        description: description,
        addedAt: DateTime.now(),
        lastRefresh: DateTime.now(),
      ),
      addons: addons,
    );
  }

  String _guessNameFromUrl(String url) {
    try {
      final uri = Uri.parse(url);
      final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
      if (segments.isNotEmpty) {
        final last = segments.last;
        return last.replaceAll(RegExp(r'\.(m3u8?|json|txt)$', caseSensitive: false), '');
      }
      return uri.host;
    } catch (_) {
      return url;
    }
  }

  Future<_FetchTextResult> _fetchText(String url) async {
    final normalized = normalizeUrl(url);
    final uri = Uri.tryParse(normalized);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return const _FetchTextResult(ok: false, error: 'URL inválida (use http/https).');
    }
    try {
      final response = await _client
          .get(uri, headers: {'User-Agent': 'PeerattV/1.1 (IPTV; M3U manager)'})
          .timeout(_timeout);
      if (response.statusCode != 200) {
        return _FetchTextResult(
          ok: false,
          error: 'Servidor respondeu HTTP ${response.statusCode}.',
          statusCode: response.statusCode,
        );
      }
      // Manifests Kodi podem vir compactados (.gz).
      final isGz = uri.path.toLowerCase().endsWith('.gz') ||
          response.bodyBytes.length >= 2 &&
              response.bodyBytes[0] == 0x1f &&
              response.bodyBytes[1] == 0x8b;
      if (isGz) {
        try {
          final bodyGz = utf8.decode(GZipCodec().decode(response.bodyBytes), allowMalformed: true);
          return _FetchTextResult(ok: true, body: bodyGz, statusCode: response.statusCode);
        } catch (_) {
          // segue com decodificação normal
        }
      }
      // Codificação: respeita charset explícito do content-type; sem charset,
      // usa UTF-8 (padrão de facto das listas IPTV), tolerando bytes inválidos.
      final contentType = response.headers['content-type'];
      String body;
      final charsetMatch =
          contentType != null ? RegExp(r'charset=([\w-]+)', caseSensitive: false).firstMatch(contentType) : null;
      final encoding = charsetMatch != null ? Encoding.getByName(charsetMatch.group(1)) : null;
      if (encoding != null && encoding.name != 'utf-8') {
        body = encoding.decode(response.bodyBytes);
      } else {
        body = utf8.decode(response.bodyBytes, allowMalformed: true);
      }
      return _FetchTextResult(ok: true, body: body, statusCode: response.statusCode);
    } catch (e) {
      return _FetchTextResult(ok: false, error: 'Falha ao baixar: $e');
    }
  }

  void dispose() => _client.close();
}

class _FetchTextResult {
  final bool ok;
  final String? error;
  final String? body;
  final int? statusCode;

  const _FetchTextResult({required this.ok, this.error, this.body, this.statusCode});
}
