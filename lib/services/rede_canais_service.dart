import 'dart:async';

import 'package:http/http.dart' as http;

import '../models/rede_canais_channel.dart';
import '../models/stream.dart';
import 'rede_canais_parser.dart';

class RedeCanaisException implements Exception {
  final String message;

  const RedeCanaisException(this.message);

  @override
  String toString() => 'RedeCanaisException: $message';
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

  /// Tries to find a direct HLS URL in the channel page.
  /// Returns null when the site only exposes a JavaScript player; the UI can
  /// then use its compatibility player without breaking the native catalog.
  Future<ChannelStream?> fetchStream(RedeCanaisChannel channel) async {
    final pageUri = Uri.parse(channel.pageUrl);
    final response = await _get(pageUri);
    final urls = RedeCanaisParser.findStreamUrls(response.body, pageUri);
    if (urls.isEmpty) return null;

    return ChannelStream(
      channel: channel.id,
      title: channel.name,
      url: urls.first,
      referrer: pageUri.toString(),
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
