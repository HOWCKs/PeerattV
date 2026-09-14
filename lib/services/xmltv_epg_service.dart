/// Parser de EPG XMLTV para listas IPTV (url-tvg / epg informado).
///
/// Baixa o guia (xml ou xml.gz), decodifica e extrai, por canal, apenas o
/// programa **atual** e o **próximo** (janela agora→+24h) — manter todo o
/// XMLTV de listas grandes em memória é inviável. Também extrai o mapa
/// `display-name → channel-id` para casar canais da lista sem tvg-id.
///
/// O parse roda em isolate (compute) para não travar a UI em guias de
/// 50–150 MB.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io' show GZipCodec, ZLibCodec, HttpException;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class EpgProgramInfo {
  final String title;
  final String? description;
  final DateTime? start;
  final DateTime? end;

  const EpgProgramInfo({
    required this.title,
    this.description,
    this.start,
    this.end,
  });

  /// Fração decorrida do programa (0..1), para barra de progresso.
  double? progress(DateTime now) {
    if (start == null || end == null) return null;
    final total = end!.difference(start!).inMilliseconds;
    if (total <= 0) return null;
    final elapsed = now.difference(start!).inMilliseconds;
    return (elapsed / total).clamp(0.0, 1.0);
  }

  String? remainingLabel(DateTime now) {
    if (end == null) return null;
    final remaining = end!.difference(now).inMinutes;
    if (remaining <= 0) return null;
    if (remaining < 60) return '$remaining min restantes';
    return '${remaining ~/ 60}h${(remaining % 60).toString().padLeft(2, '0')} restantes';
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'description': description,
        'start': start?.toIso8601String(),
        'end': end?.toIso8601String(),
      };

  static EpgProgramInfo? fromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    return EpgProgramInfo(
      title: json['title'] as String? ?? '',
      description: json['description'] as String?,
      start: DateTime.tryParse(json['start'] as String? ?? ''),
      end: DateTime.tryParse(json['end'] as String? ?? ''),
    );
  }
}

/// now/next de um canal.
class ChannelEpg {
  final EpgProgramInfo? now;
  final EpgProgramInfo? next;

  const ChannelEpg({this.now, this.next});
}

/// Resultado do guia: now/next por channel-id + mapa display-name→id.
class XmltvEpgResult {
  final Map<String, ChannelEpg> byChannel;
  final Map<String, String> nameToId;

  const XmltvEpgResult({required this.byChannel, required this.nameToId});

  /// Busca o EPG de um canal por tvg-id, ou por nome (via display-name).
  ChannelEpg? forChannel({String? tvgId, String? tvgName, String? channelName}) {
    final id = (tvgId ?? '').trim();
    if (id.isNotEmpty && byChannel.containsKey(id)) return byChannel[id];
    final candidates = [
      tvgName ?? '',
      channelName ?? '',
    ];
    for (final c in candidates) {
      final key = c.trim().toLowerCase();
      if (key.isEmpty) continue;
      final mapped = nameToId[key];
      if (mapped != null && byChannel.containsKey(mapped)) {
        return byChannel[mapped];
      }
    }
    return null;
  }
}

class XmltvLoadProgress {
  final String phase; // 'download' | 'parse'
  final double? fraction; // 0..1 (download)

  const XmltvLoadProgress({required this.phase, this.fraction});
}

class XmltvEpgService {
  /// Limite de segurança do guia descomprimido.
  static const int maxDecodedBytes = 180 * 1024 * 1024;

  final http.Client _client;

  XmltvEpgService({http.Client? client}) : _client = client ?? http.Client();

  /// Baixa e processa o guia; retorna now/next + mapa de nomes.
  Future<XmltvEpgResult> loadNowNext(
    String url, {
    void Function(XmltvLoadProgress progress)? onProgress,
  }) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw const FormatException('URL de EPG inválida.');
    }

    onProgress?.call(const XmltvLoadProgress(phase: 'download', fraction: 0));
    final request = http.Request('GET', uri)
      ..headers['User-Agent'] = 'PeerattV/1.4 (IPTV; EPG)';
    final response = await _client.send(request).timeout(const Duration(minutes: 10));

    if (response.statusCode != 200) {
      throw HttpException('Servidor respondeu HTTP ${response.statusCode}');
    }

    final declaredLength = response.contentLength ?? 0;
    final chunks = <int>[];
    var received = 0;
    await for (final chunk in response.stream) {
      chunks.addAll(chunk);
      received += chunk.length;
      if (received > maxDecodedBytes) {
        throw const FormatException('Guia de programação grande demais (limite 180 MB).');
      }
      if (declaredLength > 0) {
        onProgress?.call(XmltvLoadProgress(
          phase: 'download',
          fraction: (received / declaredLength).clamp(0.0, 1.0),
        ));
      } else {
        onProgress?.call(XmltvLoadProgress(
            phase: 'download', fraction: null));
      }
    }
    var bytes = Uint8List.fromList(chunks);

    // gzip (url-tvg costuma ser .gz) ou deflate
    if (bytes.length >= 2 && bytes[0] == 0x1f && bytes[1] == 0x8b) {
      onProgress?.call(const XmltvLoadProgress(phase: 'parse'));
      bytes = Uint8List.fromList(GZipCodec().decode(bytes));
    } else if (bytes.length >= 2 &&
        ((bytes[0] & 0x0f) == 8) &&
        !_looksLikeXmlStart(bytes)) {
      try {
        bytes = Uint8List.fromList(ZLibCodec().decode(bytes));
      } catch (_) {
        // segue como texto
      }
    }
    if (bytes.length > maxDecodedBytes) {
      throw const FormatException('Guia de programação grande demais (limite 180 MB).');
    }

    onProgress?.call(const XmltvLoadProgress(phase: 'parse'));
    final xml = utf8.decode(bytes, allowMalformed: true);
    return await compute(_parseIsolate, _ParseInput(xml, DateTime.now()));
  }

  /// Parse direto de um XMLTV em texto (útil para testes e para texto já
  /// baixado). Roda o parser em isolate.
  static Future<XmltvEpgResult> parseXmltvString(String xml, {DateTime? now}) {
    return compute(_parseIsolate, _ParseInput(xml, now ?? DateTime.now()));
  }

  static bool _looksLikeXmlStart(Uint8List bytes) {
    final head = utf8.decode(bytes.sublist(0, bytes.length > 64 ? 64 : bytes.length),
        allowMalformed: true);
    return head.trimLeft().startsWith('<');
  }

  void dispose() => _client.close();
}

/// Acumulador now/next por canal (usado no isolate).
class _EpgAgg {
  EpgProgramInfo? now;
  EpgProgramInfo? next;
}

class _ParseInput {
  final String xml;
  final DateTime now;

  const _ParseInput(this.xml, this.now);
}

/// Executa no isolate: extrai now/next por canal + mapa display-name→id.
XmltvEpgResult _parseIsolate(_ParseInput input) {
  final xml = input.xml;
  final now = input.now;
  final windowEnd = now.add(const Duration(hours: 26));

  final programmePattern =
      RegExp(r'<programme\s+([^>]*?)>(.*?)</programme>', dotAll: true);
  final attrChannel = RegExp(r'channel="([^"]*)"');
  final attrStart = RegExp(r'start="([^"]*)"');
  final attrStop = RegExp(r'stop="([^"]*)"');
  final titlePattern = RegExp(r'<title[^>]*>([^<]*)</title>');
  final descPattern = RegExp(r'<desc[^>]*>([^<]*)</desc>');

  final agg = <String, _EpgAgg>{};
  final nameToId = <String, String>{};

  final channelPattern =
      RegExp(r'<channel\s+id="([^"]*)"[^>]*>(.*?)</channel>', dotAll: true);
  final displayNamePattern = RegExp(r'<display-name[^>]*>([^<]*)</display-name>');
  for (final m in channelPattern.allMatches(xml)) {
    final id = m.group(1)?.trim() ?? '';
    if (id.isEmpty) continue;
    final names = displayNamePattern.allMatches(m.group(2) ?? '');
    for (final n in names) {
      final name = (n.group(1) ?? '').trim().toLowerCase();
      if (name.isNotEmpty && !nameToId.containsKey(name)) {
        nameToId[name] = id;
      }
    }
  }

  for (final m in programmePattern.allMatches(xml)) {
    final attrs = m.group(1) ?? '';
    final body = m.group(2) ?? '';

    final channel = attrChannel.firstMatch(attrs)?.group(1)?.trim() ?? '';
    if (channel.isEmpty) continue;

    final start = parseXmltvDateTime(attrStart.firstMatch(attrs)?.group(1));
    final stop = parseXmltvDateTime(attrStop.firstMatch(attrs)?.group(1));
    if (start == null) continue;
    if (start.isAfter(windowEnd)) continue; // longe demais

    String cleanEntities(String raw) => raw
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'")
        .trim();
    final titleMatch = titlePattern.firstMatch(body);
    final title = cleanEntities(titleMatch?.group(1) ?? '');
    final descMatch = descPattern.firstMatch(body);
    final description = descMatch != null ? cleanEntities(descMatch.group(1) ?? '') : null;
    final info = EpgProgramInfo(
      title: title.isEmpty ? 'Programa' : title,
      description: (description == null || description.isEmpty) ? null : description,
      start: start,
      end: stop,
    );

    final a = agg.putIfAbsent(channel, _EpgAgg.new);
    final isNow = start.isBefore(now) && (stop == null || stop.isAfter(now));
    if (isNow) {
      // mantém o programa corrente mais recente (em caso de sobreposição)
      if (a.now == null || (a.now!.start ?? start).isBefore(start)) {
        a.now = info;
      }
    } else if (start.isAfter(now)) {
      if (a.next == null || start.isBefore(a.next!.start ?? windowEnd)) {
        a.next = info;
      }
    }
  }

  final byChannel = agg.map(
      (channel, a) => MapEntry(channel, ChannelEpg(now: a.now, next: a.next)));
  return XmltvEpgResult(byChannel: byChannel, nameToId: nameToId);
}

/// `20260826213000 -0300` → DateTime (UTC normalizado; use toLocal()).
DateTime? parseXmltvDateTime(String? raw) {
  if (raw == null) return null;
  final s = raw.trim();
  if (s.length < 14) return null;
  final digits = s.substring(0, 14);
  final y = int.tryParse(digits.substring(0, 4));
  final mo = int.tryParse(digits.substring(4, 6));
  final d = int.tryParse(digits.substring(6, 8));
  final h = int.tryParse(digits.substring(8, 10));
  final mi = int.tryParse(digits.substring(10, 12));
  final se = int.tryParse(digits.substring(12, 14));
  if (y == null || mo == null || d == null || h == null || mi == null || se == null) {
    return null;
  }

  var utc = DateTime.utc(y, mo, d, h, mi, se);

  // Offset de fuso (ex.: -0300 / +0000), se presente.
  final tzMatch = RegExp(r'([+-])(\d{2})(\d{2})$').firstMatch(s);
  if (tzMatch != null) {
    final sign = tzMatch.group(1) == '-' ? 1 : -1; // -0300 → soma 3h para UTC
    final hh = int.tryParse(tzMatch.group(2) ?? '0') ?? 0;
    final mm = int.tryParse(tzMatch.group(3) ?? '0') ?? 0;
    utc = utc.add(Duration(hours: sign * hh, minutes: sign * mm));
  }
  return utc;
}
