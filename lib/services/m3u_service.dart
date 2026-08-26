/// Serviço de download de playlists M3U e manifests de add-ons.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/addon.dart';
import '../models/m3u_channel.dart';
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

  /// Normaliza URLs comuns antes do download.
  ///
  /// Links de página do GitHub (`github.com/u/r/blob/branch/path` ou
  /// `.../raw/...`) são convertidos para o endereço raw correspondente
  /// (`raw.githubusercontent.com`), evitando o erro clássico de baixar HTML.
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
    return M3uFetchResult(
      ok: true,
      parsed: M3uParserService.parse(body, playlistId: playlistId, playlistName: playlistName),
    );
  }

  /// Baixa um repositório de add-ons. Aceita:
  /// - Manifest JSON formato PeerattV (ver README);
  /// - Um arquivo M3U direto (vira um add-on de playlist única).
  Future<AddonManifestResult> fetchRepo(String url, {String? fallbackName}) async {
    final text = await _fetchText(url);
    if (!text.ok) {
      return AddonManifestResult(ok: false, error: text.error);
    }
    final body = text.body!;
    if (M3uParserService.looksLikeHtml(body)) {
      return const AddonManifestResult(
        ok: false,
        error: 'A URL retornou HTML. Use o link "raw" do arquivo.',
      );
    }

    if (M3uParserService.looksLikeM3u(body)) {
      // Repositório de arquivo único: o próprio M3U é o add-on.
      final name = fallbackName ?? _guessNameFromUrl(url);
      final parsed = M3uParserService.parse(body, playlistId: 'repo-preview', playlistName: name);
      final repo = AddonRepo(
        id: 'repo-${M3uChannel.stableHash(url).toRadixString(36)}',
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
