/// Canal vindo de uma lista M3U.
library;

import 'dart:convert';

class M3uChannel {
  final String id;
  final String name;
  final String url;
  final String? logo;
  final String? group;
  final String? tvgId;
  final String? referrer;
  final String? userAgent;
  final String playlistId;
  final String playlistName;
  /// Duração declarada no #EXTINF (>0 indica conteúdo gravado/VOD).
  final double? durationHint;

  const M3uChannel({
    required this.id,
    required this.name,
    required this.url,
    this.logo,
    this.group,
    this.tvgId,
    this.referrer,
    this.userAgent,
    required this.playlistId,
    required this.playlistName,
    this.durationHint,
  });

  static final RegExp _vodGroup = RegExp(
      r'filme|movie|s[ée]rie|vod|novela|anime|desenho|document[áa]rio|concert|show|collab|maraton',
      caseSensitive: false);

  /// Heurística VOD vs Ao vivo:
  /// - #EXTINF com duração positiva → VOD;
  /// - extensão de arquivo de vídeo na URL → VOD;
  /// - grupo típico de catálogo (Filmes/Séries/etc.) → VOD;
  /// - caso contrário → AO VIVO (padrão em IPTV).
  bool get isVod {
    if (durationHint != null && durationHint! > 0) return true;
    final lower = url.toLowerCase();
    if (RegExp(r'\.(mp4|mkv|avi|mov|webm|flv|mpg|mpeg)(\?|&|$)').hasMatch(lower)) {
      return true;
    }
    if (group != null && _vodGroup.hasMatch(group!)) return true;
    return false;
  }

  bool get isLive => !isVod;

  /// Hash FNV-1a determinístico (estável entre execuções, diferente de
  /// [Object.hashCode]) usado para gerar ids estáveis por canal.
  static int stableHash(String input) {
    var hash = 0x811c9dc5;
    for (final code in input.codeUnits) {
      hash ^= code & 0xff;
      hash = (hash * 0x01000193) & 0xffffffff;
      hash ^= (code >> 8) & 0xff;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash;
  }

  static String makeId(String playlistId, String name, String url) {
    final key = '$playlistId|$name|$url';
    return '$playlistId-${stableHash(key).toRadixString(36)}';
  }

  M3uChannel copyWith({String? playlistName}) {
    return M3uChannel(
      id: id,
      name: name,
      url: url,
      logo: logo,
      group: group,
      tvgId: tvgId,
      referrer: referrer,
      userAgent: userAgent,
      playlistId: playlistId,
      playlistName: playlistName ?? this.playlistName,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'url': url,
        'logo': logo,
        'group': group,
        'tvg_id': tvgId,
        'referrer': referrer,
        'user_agent': userAgent,
        'playlist_id': playlistId,
        'playlist_name': playlistName,
        'duration_hint': durationHint,
      };

  factory M3uChannel.fromJson(Map<String, dynamic> json) {
    return M3uChannel(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Canal',
      url: json['url'] as String? ?? '',
      logo: json['logo'] as String?,
      group: json['group'] as String?,
      tvgId: json['tvg_id'] as String?,
      referrer: json['referrer'] as String?,
      userAgent: json['user_agent'] as String?,
      playlistId: json['playlist_id'] as String? ?? '',
      playlistName: json['playlist_name'] as String? ?? '',
      durationHint: (json['duration_hint'] as num?)?.toDouble(),
    );
  }

  static String encodeList(List<M3uChannel> channels) =>
      jsonEncode(channels.map((c) => c.toJson()).toList());

  static List<M3uChannel> decodeList(String raw) {
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => M3uChannel.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }
}
