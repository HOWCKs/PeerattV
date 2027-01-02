import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/channel.dart';
import '../models/stream.dart';
import '../models/logo.dart';
import 'api_config.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, {this.statusCode});

  @override
  String toString() => 'ApiException: $message (status: $statusCode)';
}

class IptvApiService {
  static const Duration _timeout = Duration(seconds: 15);

  final http.Client _client;
  final String _baseUrl;

  IptvApiService({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        _baseUrl = ApiConfig.normalizeIptvBaseUrl(
          baseUrl ?? ApiConfig.iptvBaseUrl,
        );

  Future<List<Channel>> fetchChannels() async {
    final url = Uri.parse('$_baseUrl/channels.json');
    final response = await _getWithTimeout(url);
    final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
    return data.map((e) => Channel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<ChannelStream>> fetchStreams() async {
    final url = Uri.parse('$_baseUrl/streams.json');
    final response = await _getWithTimeout(url);
    final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
    return data
        .map((e) => ChannelStream.fromJson(e as Map<String, dynamic>))
        .where((s) => s.url.isNotEmpty)
        .toList();
  }

  Future<List<ChannelLogo>> fetchLogos() async {
    final url = Uri.parse('$_baseUrl/logos.json');
    final response = await _getWithTimeout(url);
    final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
    return data.map((e) => ChannelLogo.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Optional: fetch raw m3u for fallback
  Future<String> fetchM3uRaw() async {
    final url = Uri.parse('https://iptv-org.github.io/iptv/index.m3u');
    final response = await _getWithTimeout(url);
    return response.body;
  }

  Future<http.Response> _getWithTimeout(Uri url) async {
    try {
      final response = await _client.get(url).timeout(_timeout);
      if (response.statusCode != 200) {
        throw ApiException('Falha ao carregar dados: ${response.statusCode}', statusCode: response.statusCode);
      }
      return response;
    } on TimeoutException {
      throw ApiException('Tempo limite excedido ao acessar $url');
    } on http.ClientException catch (e) {
      throw ApiException('Erro de rede: ${e.message}');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Erro inesperado: $e');
    }
  }

  void dispose() {
    _client.close();
  }
}
