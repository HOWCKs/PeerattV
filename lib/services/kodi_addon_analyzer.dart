/// Analisador de conteúdo de add-ons Kodi.
///
/// Baixa o zip do add-on (datadir do repositório) e procura **playlists
/// reproduzíveis** pelo PeerattV:
/// - URLs `.m3u` / `.m3u8`;
/// - endpoints Xtream (`get.php`, `player_api`);
/// - fontes de EPG XMLTV.
///
/// Também des-ofusca (para interoperabilidade) as camadas comuns de
/// empacotamento de add-ons BR: `exec((_)(b'...'))` = zlib(base64(reverse)).
/// Se o add-on for um *scraper* puro (sem lista embutida), o relatório
/// indica isso com transparência — esse tipo de conteúdo roda somente
/// dentro do Kodi (Python).
library;

import 'dart:convert';
import 'dart:io' show ZLibCodec;
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:http/http.dart' as http;

import '../models/addon.dart';
import 'kodi_repo_service.dart';
import 'kodi_settings_service.dart';

class KodiContentReport {
  final String addonId;
  final String? version;
  final List<Uri> m3uUrls;
  final List<Uri> xtreamUrls;
  final List<Uri> epgUrls;
  final List<String> sourceSites;
  final int layersDecoded;
  final int filesScanned;
  final String? zipUrl;
  final String? error;
  /// Template de configuração (resources/settings.xml) do add-on, se houver.
  final KodiSettingsTemplate? settings;

  const KodiContentReport({
    required this.addonId,
    this.version,
    required this.m3uUrls,
    required this.xtreamUrls,
    required this.epgUrls,
    required this.sourceSites,
    required this.layersDecoded,
    required this.filesScanned,
    this.zipUrl,
    this.error,
    this.settings,
  });

  bool get hasPlaylists => m3uUrls.isNotEmpty || xtreamUrls.isNotEmpty;
  bool get ok => error == null;
}

class KodiAddonAnalyzer {
  static const Duration _timeout = Duration(seconds: 90);

  final http.Client _client;

  KodiAddonAnalyzer({http.Client? client}) : _client = client ?? http.Client();

  /// Baixa e analisa o zip do add-on.
  Future<KodiContentReport> analyze(Addon addon) async {
    final versions = <String?>[
      addon.version,
      if (addon.version != null && addon.version!.contains('+'))
        addon.version!.split('+').first,
    ].whereType<String>().toSet().toList();

    final candidates = <String>[];
    for (final v in versions) {
      final url = KodiRepoService.zipUrlFor(
        addon.copyWith(version: v),
      );
      if (url != null) candidates.add(url);
    }
    if (candidates.isEmpty) {
      return KodiContentReport(
        addonId: addon.id,
        version: addon.version,
        m3uUrls: const [],
        xtreamUrls: const [],
        epgUrls: const [],
        sourceSites: const [],
        layersDecoded: 0,
        filesScanned: 0,
        error: 'Sem datadir/versão conhecidos para baixar o zip do add-on.',
      );
    }

    for (final url in candidates) {
      try {
        final response =
            await _client.get(Uri.parse(url)).timeout(_timeout);
        if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
          return analyzeBytes(response.bodyBytes, addon, zipUrl: url);
        }
      } catch (_) {
        // tenta a próxima variante de versão
      }
    }
    return KodiContentReport(
      addonId: addon.id,
      version: addon.version,
      m3uUrls: const [],
      xtreamUrls: const [],
      epgUrls: const [],
      sourceSites: const [],
      layersDecoded: 0,
      filesScanned: 0,
      error: 'Não foi possível baixar o zip do add-on no repositório.',
    );
  }

  KodiContentReport analyzeBytes(
    Uint8List bytes,
    Addon addon, {
    String? zipUrl,
  }) {
    try {
      final archive = ZipDecoder().decodeBytes(bytes);
      final allText = StringBuffer();
      var layers = 0;
      var files = 0;
      String? settingsXml;

      for (final file in archive.files) {
        if (!file.isFile) continue;
        final name = file.name.toLowerCase();
        if (!_isTextCandidate(name)) continue;
        files++;
        final content =
            utf8.decode(file.content as List<int>, allowMalformed: true);
        allText.writeln(content);
        if (settingsXml == null &&
            name.contains('settings') &&
            name.endsWith('.xml')) {
          settingsXml = content;
        }
        final (decoded, usedLayers) = _decodeObfuscated(content);
        layers += usedLayers;
        if (usedLayers > 0) allText.writeln(decoded);
      }

      KodiSettingsTemplate? settings;
      if (settingsXml != null) {
        try {
          settings = parseKodiSettingsXml(settingsXml);
        } catch (_) {
          settings = null;
        }
      }

      return _reportFromText(addon, allText.toString(),
          layers: layers, files: files, zipUrl: zipUrl, settings: settings);
    } catch (e) {
      return KodiContentReport(
        addonId: addon.id,
        version: addon.version,
        m3uUrls: const [],
        xtreamUrls: const [],
        epgUrls: const [],
        sourceSites: const [],
        layersDecoded: 0,
        filesScanned: 0,
        error: 'Zip inválido ou corrompido: $e',
      );
    }
  }

  KodiContentReport _reportFromText(
    Addon addon,
    String text, {
    required int layers,
    required int files,
    String? zipUrl,
    KodiSettingsTemplate? settings,
  }) {
    final urlPattern =
        RegExp(r"https?://[^\s'<>\\)\]\}]+", caseSensitive: false);

    final m3u = <Uri>{};
    final xtream = <Uri>{};
    final epg = <Uri>{};
    final sites = <String>{};

    for (final raw in urlPattern.allMatches(text)) {
      final s = raw.group(0)!;
      final uri = Uri.tryParse(s);
      if (uri == null) continue;
      if (uri.scheme != 'http' && uri.scheme != 'https') continue;
      final lower = s.toLowerCase();

      if (RegExp(r'\.m3u8?($|[?#])').hasMatch(lower) ||
          lower.contains('/m3u') && lower.endsWith('.txt')) {
        m3u.add(uri);
      } else if (lower.contains('get.php') || lower.contains('player_api')) {
        xtream.add(uri);
      } else if (lower.contains('xmltv') ||
          lower.endsWith('.xml.gz') && lower.contains('epg') ||
          lower.contains('epg.') && lower.endsWith('.gz')) {
        epg.add(uri);
      } else if (!lower.contains('127.0.0.1') &&
          !lower.contains('localhost') &&
          !lower.contains('imgur.com') &&
          !lower.contains('github.com') &&
          !lower.contains('kodi.tv') &&
          !lower.contains('vimeo.com') &&
          !lower.contains('gnu.org')) {
        if (sites.length < 20) sites.add(uri.host);
      }
    }

    return KodiContentReport(
      addonId: addon.id,
      version: addon.version,
      m3uUrls: m3u.toList(),
      xtreamUrls: xtream.toList(),
      epgUrls: epg.toList(),
      sourceSites: sites.toList(),
      layersDecoded: layers,
      filesScanned: files,
      zipUrl: zipUrl,
      settings: settings,
    );
  }

  /// Decodifica iterativamente `exec((_)(b'...'))` — zlib(base64(reverse)).
  /// Retorna (texto acumulado, camadas decodificadas).
  static (String, int) _decodeObfuscated(String text) {
    final pattern = RegExp(r"exec\(\(_\)\(b'([^']+)'\)\)");
    var current = text;
    final accumulated = StringBuffer();
    var layers = 0;

    while (layers < 8) {
      final m = pattern.firstMatch(current);
      if (m == null) break;
      final payload = m.group(1)!;
      final decoded = _tryZlibB64(payload, reversed: true) ??
          _tryZlibB64(payload, reversed: false);
      if (decoded == null) break;
      accumulated.writeln(decoded);
      current = decoded;
      layers++;
    }
    return (accumulated.toString(), layers);
  }

  static String? _tryZlibB64(String payload, {required bool reversed}) {
    try {
      var s = payload;
      if (reversed) s = String.fromCharCodes(s.codeUnits.reversed);
      // normaliza padding
      final pad = (4 - (s.length % 4)) % 4;
      s = s + ('=' * pad);
      final bytes = base64.decode(s);
      return utf8.decode(ZLibCodec().decode(bytes), allowMalformed: true);
    } catch (_) {
      return null;
    }
  }

  static bool _isTextCandidate(String name) =>
      name.endsWith('.py') ||
      name.endsWith('.xml') ||
      name.endsWith('.json') ||
      name.endsWith('.txt');

  void dispose() => _client.close();
}
