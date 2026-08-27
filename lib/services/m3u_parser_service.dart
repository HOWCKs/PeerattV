/// Parser de playlists M3U (padrão IPTV / compatível Kodi).
///
/// Suporta:
/// - `#EXTM3U` com atributos `url-tvg` / `x-tvg-url` (EPG XMLTV);
/// - `#EXTINF` com atributos `tvg-id`, `tvg-name`, `tvg-logo`, `group-title`,
///   `user-agent` e `http-referrer` (valores entre aspas ou soltos);
/// - `#EXTGRP:` para grupo da entrada seguinte;
/// - `#EXTVLCOPT:http-user-agent=` e `#EXTVLCOPT:http-referrer=`;
/// - `#KODIPROP` e demais diretivas são ignoradas com segurança;
/// - URLs apenas http/https (protocolos não reproduzíveis são contabilizados
///   como ignorados).
library;

import '../models/m3u_channel.dart';

class M3uParseResult {
  final List<M3uChannel> channels;
  final String? epgUrl;
  final int ignoredEntries;

  const M3uParseResult({
    required this.channels,
    this.epgUrl,
    this.ignoredEntries = 0,
  });
}

class M3uParserService {
  /// Tamanho máximo por segurança (listas gigantes não devem travar o app).
  static const int maxChannels = 20000;

  static final RegExp _attrQuoted = RegExp('([A-Za-z0-9_-]+)="([^"]*)"');
  static final RegExp _attrBare = RegExp('([A-Za-z0-9_-]+)=([^\\s",]+)');
  static final RegExp _schemeOk = RegExp(r'^(https?://)', caseSensitive: false);

  /// Retorna true se o conteúdo parece ser uma playlist M3U.
  static bool looksLikeM3u(String content) {
    final t = content.trimLeft();
    return t.startsWith('#EXTM3U') || t.contains('#EXTINF');
  }

  /// Retorna true se o conteúdo parece ser HTML (erro comum de URLs inválidas).
  static bool looksLikeHtml(String content) {
    final t = content.trimLeft().toLowerCase();
    return t.startsWith('<!doctype html') || t.startsWith('<html');
  }

  static M3uParseResult parse(
    String content, {
    required String playlistId,
    required String playlistName,
  }) {
    if (looksLikeHtml(content)) {
      return M3uParseResult(channels: const [], ignoredEntries: 0);
    }

    final channels = <M3uChannel>[];
    String? epgUrl;
    int ignored = 0;

    double? pendingDuration;
    String? pendingName;
    String? pendingLogo;
    String? pendingGroup;
    String? pendingTvgId;
    String? pendingReferrer;
    String? pendingUserAgent;
    bool hasPendingEntry = false;

    for (final rawLine in content.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      if (line.startsWith('#EXTM3U')) {
        final attrs = _parseAttrs(line.substring('#EXTM3U'.length));
        epgUrl ??= attrs['url-tvg'] ?? attrs['x-tvg-url'] ?? attrs['url-tvg-url'];
        continue;
      }

      if (line.startsWith('#EXTINF')) {
        // Fecha uma entrada anterior sem URL (inválida).
        if (hasPendingEntry) ignored++;
        final durMatch =
            RegExp(r'^#EXTINF:\s*(-?\d+(?:\.\d+)?)').firstMatch(line);
        pendingDuration =
            durMatch != null ? double.tryParse(durMatch.group(1)!) : null;
        final attrPart = _attrsOfExtInf(line);
        final attrs = _parseAttrs(attrPart);
        pendingName = _nameOfExtInf(line, attrPart.length);
        pendingName = (pendingName == null || pendingName.trim().isEmpty)
            ? (attrs['tvg-name'] ?? 'Sem nome')
            : pendingName.trim();
        // Só sobrescreve quando o atributo existe — assim valores vindos de
        // #EXTGRP / #EXTVLCOPT pendentes não são descartados pelo EXTINF.
        final logo = _clean(attrs['tvg-logo']);
        if (logo != null) pendingLogo = logo;
        final group = _clean(attrs['group-title']);
        if (group != null) pendingGroup = group;
        final tvg = _clean(attrs['tvg-id']);
        if (tvg != null) pendingTvgId = tvg;
        final ua = _clean(attrs['user-agent']);
        if (ua != null) pendingUserAgent = ua;
        final ref = _clean(attrs['http-referrer'] ?? attrs['referrer']);
        if (ref != null) pendingReferrer = ref;
        hasPendingEntry = true;
        continue;
      }

      if (line.startsWith('#EXTGRP')) {
        final idx = line.indexOf(':');
        if (idx >= 0 && idx + 1 < line.length) {
          pendingGroup ??= line.substring(idx + 1).trim();
        }
        continue;
      }

      if (line.startsWith('#EXTVLCOPT')) {
        final idx = line.indexOf(':');
        final opt = idx >= 0 ? line.substring(idx + 1) : '';
        final eq = opt.indexOf('=');
        if (eq > 0) {
          final key = opt.substring(0, eq).trim().toLowerCase();
          final value = opt.substring(eq + 1).trim();
          if (key == 'http-user-agent') pendingUserAgent ??= value;
          if (key == 'http-referrer') pendingReferrer ??= value;
        }
        continue;
      }

      if (line.startsWith('#')) continue; // #KODIPROP, #PLAYLIST, comentários

      // Linha de URL
      if (hasPendingEntry && _schemeOk.hasMatch(line)) {
        channels.add(M3uChannel(
          id: M3uChannel.makeId(playlistId, pendingName ?? 'Sem nome', line),
          name: pendingName ?? 'Sem nome',
          url: line,
          logo: pendingLogo,
          group: (pendingGroup == null || pendingGroup.isEmpty)
              ? null
              : pendingGroup,
          tvgId: pendingTvgId,
          referrer: pendingReferrer,
          userAgent: pendingUserAgent,
          playlistId: playlistId,
          playlistName: playlistName,
          durationHint: pendingDuration,
        ));
        if (channels.length >= maxChannels) break;
      } else if (hasPendingEntry) {
        ignored++;
      }
      hasPendingEntry = false;
      pendingDuration = null;
      pendingName = null;
      pendingLogo = null;
      pendingGroup = null;
      pendingTvgId = null;
      pendingReferrer = null;
      pendingUserAgent = null;
    }
    if (hasPendingEntry) ignored++;

    return M3uParseResult(
      channels: channels,
      epgUrl: (epgUrl == null || epgUrl.isEmpty) ? null : epgUrl,
      ignoredEntries: ignored,
    );
  }

  /// Extrai o trecho de atributos de uma linha #EXTINF (após a duração,
  /// antes da vírgula que precede o nome — ignorando vírgulas dentro de
  /// aspas).
  static String _attrsOfExtInf(String line) {
    final colon = line.indexOf(':');
    if (colon < 0) return '';
    final rest = line.substring(colon + 1);
    bool inQuotes = false;
    for (var i = 0; i < rest.length; i++) {
      final ch = rest[i];
      if (ch == '"') {
        inQuotes = !inQuotes;
      } else if (ch == ',' && !inQuotes) {
        return rest.substring(0, i);
      }
    }
    return rest;
  }

  /// Nome do canal = texto após a vírgula separadora (fora de aspas).
  /// [attrsLength] é o comprimento do trecho de atributos — que é exatamente
  /// o índice da vírgula dentro de `rest`.
  static String? _nameOfExtInf(String line, int attrsLength) {
    final colon = line.indexOf(':');
    if (colon < 0) return null;
    final rest = line.substring(colon + 1);
    final commaIdx = attrsLength;
    if (commaIdx >= rest.length) return null; // sem vírgula → sem nome
    if (rest[commaIdx] != ',') return null; // defensivo
    return rest.substring(commaIdx + 1).trim();
  }

  static Map<String, String> _parseAttrs(String input) {
    final attrs = <String, String>{};
    for (final m in _attrQuoted.allMatches(input)) {
      final key = m.group(1)!.toLowerCase();
      final value = m.group(2)!;
      if (value.isNotEmpty) attrs[key] = value;
    }
    // Atributos sem aspas (listas malformadas), ignorando chaves já vistas.
    for (final m in _attrBare.allMatches(input)) {
      final key = m.group(1)!.toLowerCase();
      if (!attrs.containsKey(key)) {
        final value = m.group(2)!;
        if (value.isNotEmpty) attrs[key] = value;
      }
    }
    return attrs;
  }

  static String? _clean(String? value) {
    if (value == null) return null;
    final v = value.trim();
    return v.isEmpty ? null : v;
  }
}
