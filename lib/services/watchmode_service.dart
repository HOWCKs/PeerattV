/// Serviço da Watchmode API — "Onde Assistir".
///
/// Endpoints usados (REST, apiKey via query param):
/// - GET /v1/search/?searchField=X&search_type=1  → títulos (filme/série)
/// - GET /v1/title/{wmId}/details/                → metadados
/// - GET /v1/title/{wmId}/sources/                → onde assistir (por região)
///
/// Plano Developer (free): 2.500 req/mês, até 3 países, atribuição
/// obrigatória ("Streaming data by Watchmode.com").
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class WatchmodeConfig {
  WatchmodeConfig._();
  static const String apiKey = 'kHouv0PVzfnzFpn8TVx8qr2XGHIkuikczPUPQt8U';
  static const String attribution = 'Streaming data by Watchmode.com';
  /// Regiões do plano free (escolha até 3 na conta; BRA é a padrão do app).
  static const String defaultRegion = 'BRA';
}

class WatchmodeTitle {
  final String wmId;
  final String name;
  final String type; // 'movie' | 'tv_series'
  final int? year;
  final String? imdbId;
  final String? posterUrl;

  const WatchmodeTitle({
    required this.wmId,
    required this.name,
    required this.type,
    this.year,
    this.imdbId,
    this.posterUrl,
  });

  bool get isSeries => type == 'tv_series';

  factory WatchmodeTitle.fromJson(Map<String, dynamic> j) => WatchmodeTitle(
        wmId: (j['id'] ?? '').toString(),
        name: j['name'] as String? ?? '',
        type: j['type'] as String? ?? 'movie',
        year: int.tryParse((j['year'] ?? '').toString()),
        imdbId: j['imdb_id'] as String?,
        posterUrl: j['image_url'] as String?,
      );
}

class WatchmodeSource {
  final String sourceId;
  final String name;
  final String type; // sub | free | rent | buy | tv
  final String region;
  final String webUrl;
  final String? androidUrl;

  const WatchmodeSource({
    required this.sourceId,
    required this.name,
    required this.type,
    required this.region,
    required this.webUrl,
    this.androidUrl,
  });

  bool get isSubscription => type == 'sub';
  bool get isFree => type == 'free';
  bool get isRentOrBuy => type == 'rent' || type == 'buy';

  String get typeLabel {
    switch (type) {
      case 'sub':
        return 'Assinatura';
      case 'free':
        return 'Grátis';
      case 'rent':
        return 'Alugar';
      case 'buy':
        return 'Comprar';
      case 'tv':
        return 'TV';
      default:
        return type;
    }
  }

  factory WatchmodeSource.fromJson(Map<String, dynamic> j) => WatchmodeSource(
        sourceId: (j['source_id'] ?? '').toString(),
        name: j['name'] as String? ?? '',
        type: j['type'] as String? ?? '',
        region: j['region'] as String? ?? '',
        webUrl: j['web_url'] as String? ?? '',
        androidUrl: j['android_url'] as String?,
      );
}

class WatchmodeDetails {
  final String wmId;
  final String title;
  final int? year;
  final int? runtimeMinutes;
  final String? plot;
  final String? posterUrl;
  final double? userRating;
  final double? criticScore;
  final List<String> genres;
  final String? imdbId;

  const WatchmodeDetails({
    required this.wmId,
    required this.title,
    this.year,
    this.runtimeMinutes,
    this.plot,
    this.posterUrl,
    this.userRating,
    this.criticScore,
    this.genres = const [],
    this.imdbId,
  });

  factory WatchmodeDetails.fromJson(Map<String, dynamic> j) =>
      WatchmodeDetails(
        wmId: (j['id'] ?? '').toString(),
        title: j['title'] as String? ?? '',
        year: int.tryParse((j['year'] ?? '').toString()),
        runtimeMinutes: int.tryParse((j['runtime'] ?? '').toString()),
        plot: j['plot_overview'] as String?,
        posterUrl: j['poster'] as String?,
        userRating: (j['user_rating'] as num?)?.toDouble(),
        criticScore: (j['critic_score'] as num?)?.toDouble(),
        genres: (j['genre_names'] as List?)?.map((e) => e.toString()).toList() ??
            const [],
        imdbId: j['imdb_id'] as String?,
      );
}

class WatchmodeService {
  static const String _base = 'https://api.watchmode.com/v1';
  static const Duration _timeout = Duration(seconds: 20);

  final http.Client _client;

  WatchmodeService({http.Client? client}) : _client = client ?? http.Client();

  Uri _uri(String path, Map<String, String> extra) {
    final q = <String, String>{
      'apiKey': WatchmodeConfig.apiKey,
      ...extra,
    };
    return Uri.parse('$_base$path').replace(queryParameters: q);
  }

  Future<dynamic> _get(Uri uri) async {
    final resp = await _client.get(uri).timeout(_timeout);
    if (resp.statusCode != 200) {
      throw WatchmodeException(
          'Watchmode respondeu HTTP ${resp.statusCode}');
    }
    return jsonDecode(utf8.decode(resp.bodyBytes, allowMalformed: true));
  }

  /// Busca títulos por nome (search_type=1 = nome).
  Future<List<WatchmodeTitle>> search(String query) async {
    if (query.trim().isEmpty) return [];
    final data = await _get(_uri('/search/', {
      'search_field': query.trim(),
      'search_type': '1',
    }));
    final results = data['title_results'];
    if (results is! List) return const [];
    // Limita a 20 para poupar cota do plano free.
    return results
        .whereType<Map<String, dynamic>>()
        .take(20)
        .map(WatchmodeTitle.fromJson)
        .toList();
  }

  /// Detalhes do título.
  Future<WatchmodeDetails> details(String wmId) async {
    final data = await _get(_uri('/title/$wmId/details/', const {}));
    return WatchmodeDetails.fromJson(
        data as Map<String, dynamic>);
  }

  /// Onde assistir (por região; BRA padrão).
  Future<List<WatchmodeSource>> sources(String wmId,
      {String region = WatchmodeConfig.defaultRegion}) async {
    final data = await _get(_uri('/title/$wmId/sources/', {'region': region}));
    if (data is! List) return const [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(WatchmodeSource.fromJson)
        .toList();
  }

  /// Dedup por serviço: mantém 1 fonte por serviço/region (prioridade
  /// assinatura > grátis > alugar > comprar > tv).
  static List<WatchmodeSource> dedupeByService(List<WatchmodeSource> srcs) {
    final priority = {'sub': 0, 'free': 1, 'rent': 2, 'buy': 3, 'tv': 4};
    final best = <String, WatchmodeSource>{};
    for (final s in srcs) {
      final key = '${s.name}|${s.region}';
      final cur = best[key];
      if (cur == null ||
          (priority[s.type] ?? 9) < (priority[cur.type] ?? 9)) {
        best[key] = s;
      }
    }
    final list = best.values.toList();
    list.sort((a, b) {
      final byType = (priority[a.type] ?? 9).compareTo(priority[b.type] ?? 9);
      return byType != 0 ? byType : a.name.compareTo(b.name);
    });
    return list;
  }

  void dispose() => _client.close();
}

class WatchmodeException implements Exception {
  final String message;
  WatchmodeException(this.message);
  @override
  String toString() => message;
}
