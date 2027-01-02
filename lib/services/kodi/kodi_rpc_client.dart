import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'kodi_diagnostics.dart';
import 'kodi_types.dart';

/// Cliente JSON-RPC 2.0 para o servidor local do Kodi.
///
/// Esta implementação é usada somente pelo adaptador Android (`io`). A versão
/// web não exporta nem instancia este cliente.
class KodiRpcClient {
  KodiRpcClient({
    http.Client? client,
    Uri? endpoint,
    KodiDiagnosticStore? diagnostics,
    this.timeout = const Duration(seconds: 5),
  })  : _client = client ?? http.Client(),
        _endpoint =
            endpoint ?? Uri.parse('http://127.0.0.1:8080/jsonrpc'),
        _diagnostics = diagnostics,
        _ownsClient = client == null;

  final http.Client _client;
  final Uri _endpoint;
  final KodiDiagnosticStore? _diagnostics;
  final bool _ownsClient;
  final Duration timeout;
  int _nextId = 1;

  static final RegExp _addonIdPattern = RegExp(
    r'^[A-Za-z0-9][A-Za-z0-9._-]{0,255}$',
  );

  /// Confirma se o JSON-RPC do Kodi está respondendo de verdade.
  Future<bool> isAvailable() async {
    try {
      final result = await call('JSONRPC.Version');
      return result is Map && result['version'] is Map;
    } catch (error) {
      // A disponibilidade continua sendo false, mas a causa fica registrada
      // para a tela de diagnóstico em vez de ser apenas silenciada.
      _diagnostics?.recordError(error, operation: 'isAvailable');
      return false;
    }
  }

  /// Lista somente add-ons de vídeo instalados e habilitados.
  Future<List<KodiAddon>> listVideoAddons() async {
    final result = await call('Addons.GetAddons', <String, dynamic>{
      'type': 'video',
      'enabled': true,
      'installed': true,
      'properties': <String>['name', 'version', 'enabled', 'installed'],
    });
    if (result is! Map) {
      throw const KodiBridgeException(
        'invalid_response',
        'O Kodi não retornou a lista de add-ons esperada.',
      );
    }
    final rawAddons = result['addons'];
    if (rawAddons is! List) {
      throw const KodiBridgeException(
        'invalid_response',
        'O Kodi não retornou a lista de add-ons esperada.',
      );
    }

    return rawAddons.map((dynamic item) {
      if (item is! Map) {
        throw const KodiBridgeException(
          'invalid_response',
          'O Kodi retornou um add-on com formato inválido.',
        );
      }
      return KodiAddon.fromJson(Map<String, dynamic>.from(item));
    }).toList();
  }

  /// Executa um add-on que já está instalado e habilitado no Kodi.
  ///
  /// Não há instalação automática de ZIP, repositório ou URL neste método.
  Future<void> openAddon(String addonId) async {
    final id = _validateAddonId(addonId);
    final addons = await listVideoAddons();
    final isInstalled = addons.any(
      (addon) =>
          addon.id == id && addon.enabled && addon.installed,
    );
    if (!isInstalled) {
      throw KodiBridgeException(
        'addon_not_installed',
        'O add-on não está instalado e habilitado no runtime Kodi: $id',
      );
    }

    await call('Addons.ExecuteAddon', <String, dynamic>{
      'addonid': id,
      'params': <String, String>{},
      'wait': false,
    });
  }

  /// Para os players de vídeo ativos e informa se algum foi parado.
  Future<bool> stopVideoPlayback() async {
    final result = await call('Player.GetActivePlayers');
    if (result is! List) {
      throw const KodiBridgeException(
        'invalid_response',
        'O Kodi não retornou os players ativos esperados.',
      );
    }

    var stopped = false;
    for (final dynamic item in result) {
      if (item is! Map || item['type'] != 'video') continue;
      final playerId = item['playerid'];
      if (playerId is! num) continue;
      await call('Player.Stop', <String, dynamic>{
        'playerid': playerId.toInt(),
      });
      stopped = true;
    }
    return stopped;
  }

  /// Executa um método JSON-RPC e valida envelope, id e erro da resposta.
  Future<dynamic> call(
    String method, [
    Map<String, dynamic>? params,
  ]) async {
    final requestId = _nextId++;
    final requestBody = <String, dynamic>{
      'jsonrpc': '2.0',
      'id': requestId,
      'method': method,
      'params': params ?? <String, dynamic>{},
    };

    final http.Response response;
    try {
      response = await _client
          .post(
            _endpoint,
            headers: <String, String>{
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(requestBody),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const KodiBridgeException(
        'timeout',
        'O Kodi não respondeu a tempo.',
      );
    } on http.ClientException catch (error) {
      throw KodiBridgeException(
        'network',
        'Falha de comunicação com o Kodi: ${error.message}',
      );
    }

    if (response.statusCode != 200) {
      throw KodiBridgeException(
        'http_${response.statusCode}',
        'O servidor JSON-RPC do Kodi retornou HTTP ${response.statusCode}.',
      );
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw const KodiBridgeException(
        'invalid_response',
        'O Kodi retornou JSON inválido.',
      );
    }
    if (decoded is! Map) {
      throw const KodiBridgeException(
        'invalid_response',
        'A resposta JSON-RPC do Kodi não é um objeto.',
      );
    }

    final responseMap = Map<String, dynamic>.from(decoded);
    if (responseMap['id'] != requestId) {
      throw const KodiBridgeException(
        'invalid_response',
        'A resposta JSON-RPC do Kodi tem um id diferente da requisição.',
      );
    }

    final error = responseMap['error'];
    if (error != null) {
      final errorMap = error is Map
          ? Map<String, dynamic>.from(error)
          : <String, dynamic>{};
      throw KodiBridgeException(
        errorMap['code']?.toString() ?? 'rpc_error',
        errorMap['message']?.toString() ?? 'Erro JSON-RPC do Kodi.',
        errorMap['data'],
      );
    }
    if (!responseMap.containsKey('result')) {
      throw const KodiBridgeException(
        'invalid_response',
        'A resposta JSON-RPC do Kodi não contém result.',
      );
    }
    return responseMap['result'];
  }

  static String _validateAddonId(String value) {
    final id = value.trim();
    if (!_addonIdPattern.hasMatch(id)) {
      throw ArgumentError.value(
        value,
        'addonId',
        'Identificador de add-on Kodi inválido.',
      );
    }
    return id;
  }

  void dispose() {
    if (_ownsClient) _client.close();
  }
}
