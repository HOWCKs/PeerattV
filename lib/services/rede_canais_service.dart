import 'dart:async';

import 'package:http/http.dart' as http;

import '../models/rede_canais_channel.dart';
import '../models/stream.dart';
import 'rede_canais_parser.dart';

class RedeCanaisException implements Exception {
  final String message;

  const RedeCanaisException(this.message);

  @override
  String toString() => 'GradeCanais: $message';
}

class RedeCanaisService {
  static final Uri catalogUri = Uri.parse('https://www.redecanais.am/canais-de-tv/');

  final http.Client _client;
  final Duration _timeout;

  RedeCanaisService({
    http.Client? client,
    Duration timeout = const Duration(seconds: 20),
  })  : _client = client ?? http.Client(),
        _timeout = timeout;

  Future<List<RedeCanaisChannel>> fetchChannels() async {
    final response = await _get(catalogUri);
    return RedeCanaisParser.parseCatalog(response.body, catalogUri);
  }

  /// Returns only an explicitly authorized HLS source.
  ///
  /// A URL merely discovered in HTML is not treated as authorization. When no
  /// authorized URL is supplied, the UI uses the official RedeCanais player.
  Future<ChannelStream?> fetchStream(RedeCanaisChannel channel) async {
    final authorizedUrl = channel.authorizedHlsUrl?.trim();
    if (authorizedUrl == null || authorizedUrl.isEmpty) return null;

    final uri = Uri.tryParse(authorizedUrl);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        !uri.path.toLowerCase().endsWith('.m3u8')) {
      return null;
    }

    return ChannelStream(
      channel: channel.id,
      title: channel.name,
      url: authorizedUrl,
      referrer: channel.pageUrl,
    );
  }

  Future<http.Response> _get(Uri uri) async {
    try {
      final response = await _client
          .get(uri, headers: const {'Accept': 'text/html,application/xhtml+xml'})
          .timeout(_timeout);
      if (response.statusCode != 200) {
        throw RedeCanaisException('Falha ao carregar ${uri.host}: HTTP ${response.statusCode}');
      }
      return response;
    } on TimeoutException {
      throw RedeCanaisException('Tempo limite ao acessar ${uri.host}');
    } on http.ClientException catch (error) {
      throw RedeCanaisException('Erro de rede: ${error.message}');
    } on RedeCanaisException {
      rethrow;
    } catch (error) {
      throw RedeCanaisException('Erro inesperado: $error');
    }
  }

  void dispose() {
    _client.close();
  }
}
