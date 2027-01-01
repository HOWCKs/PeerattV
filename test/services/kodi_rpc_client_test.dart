import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peerattv/services/kodi/kodi_rpc_client.dart';
import 'package:peerattv/services/kodi/kodi_types.dart';

void main() {
  Map<String, dynamic> requestBody(http.Request request) =>
      Map<String, dynamic>.from(jsonDecode(request.body) as Map);

  http.Response reply(http.Request request, Object? result) {
    final body = requestBody(request);
    return http.Response(
      jsonEncode(<String, dynamic>{
        'jsonrpc': '2.0',
        'id': body['id'],
        'result': result,
      }),
      200,
      headers: <String, String>{'content-type': 'application/json'},
    );
  }

  KodiRpcClient clientFor(MockClient client) => KodiRpcClient(
        client: client,
        endpoint: Uri.parse('http://127.0.0.1:8080/jsonrpc'),
      );

  test('isAvailable confirma uma resposta real do JSONRPC.Version', () async {
    late Map<String, dynamic> sent;
    final client = clientFor(MockClient((request) async {
      sent = requestBody(request);
      return reply(request, <String, dynamic>{
        'version': <String, dynamic>{'major': 13, 'minor': 0, 'patch': 0},
      });
    }));

    expect(await client.isAvailable(), isTrue);
    expect(sent['method'], 'JSONRPC.Version');
    expect(sent['jsonrpc'], '2.0');
  });

  test('isAvailable retorna false quando o runtime não responde', () async {
    final client = clientFor(MockClient((request) async {
      throw http.ClientException('runtime offline');
    }));

    expect(await client.isAvailable(), isFalse);
  });

  test('listVideoAddons lê somente add-ons instalados e habilitados', () async {
    late Map<String, dynamic> sent;
    final client = clientFor(MockClient((request) async {
      sent = requestBody(request);
      return reply(request, <String, dynamic>{
        'addons': <dynamic>[
          <String, dynamic>{
            'addonid': 'plugin.video.Exemplo',
            'name': 'Exemplo',
            'version': '1.2.3',
            'enabled': true,
            'installed': true,
          },
        ],
      });
    }));

    final addons = await client.listVideoAddons();

    expect(addons, hasLength(1));
    expect(addons.single.id, 'plugin.video.Exemplo');
    expect(addons.single.name, 'Exemplo');
    expect(addons.single.version, '1.2.3');
    expect(sent['method'], 'Addons.GetAddons');
    expect(sent['params']['type'], 'video');
    expect(sent['params']['enabled'], isTrue);
    expect(sent['params']['installed'], isTrue);
  });

  test('openAddon executa somente um add-on já instalado', () async {
    final methods = <String>[];
    final client = clientFor(MockClient((request) async {
      final body = requestBody(request);
      final method = body['method'] as String;
      methods.add(method);
      if (method == 'Addons.GetAddons') {
        return reply(request, <String, dynamic>{
          'addons': <dynamic>[
            <String, dynamic>{
              'addonid': 'plugin.video.Exemplo',
              'name': 'Exemplo',
              'enabled': true,
              'installed': true,
            },
          ],
        });
      }
      if (method == 'Addons.ExecuteAddon') {
        expect(body['params']['addonid'], 'plugin.video.Exemplo');
        expect(body['params']['wait'], isFalse);
        return reply(request, 'OK');
      }
      throw StateError('Método inesperado: $method');
    }));

    await client.openAddon('plugin.video.Exemplo');

    expect(methods, <String>['Addons.GetAddons', 'Addons.ExecuteAddon']);
  });

  test('openAddon não executa um add-on ausente', () async {
    var calls = 0;
    final client = clientFor(MockClient((request) async {
      calls++;
      return reply(request, <String, dynamic>{'addons': <dynamic>[]});
    }));

    await expectLater(
      client.openAddon('plugin.video.Ausente'),
      throwsA(
        isA<KodiBridgeException>().having(
          (error) => error.code,
          'code',
          'addon_not_installed',
        ),
      ),
    );
    expect(calls, 1);
  });

  test('stopVideoPlayback para somente players de vídeo', () async {
    final stoppedPlayers = <int>[];
    final client = clientFor(MockClient((request) async {
      final body = requestBody(request);
      if (body['method'] == 'Player.GetActivePlayers') {
        return reply(request, <dynamic>[
          <String, dynamic>{'playerid': 1, 'type': 'video'},
          <String, dynamic>{'playerid': 2, 'type': 'audio'},
        ]);
      }
      if (body['method'] == 'Player.Stop') {
        stoppedPlayers.add(body['params']['playerid'] as int);
        return reply(request, 'OK');
      }
      throw StateError('Método inesperado: ${body['method']}');
    }));

    expect(await client.stopVideoPlayback(), isTrue);
    expect(stoppedPlayers, <int>[1]);
  });

  test('erros JSON-RPC são convertidos em KodiBridgeException', () async {
    final client = clientFor(MockClient((request) async {
      final body = requestBody(request);
      return http.Response(
        jsonEncode(<String, dynamic>{
          'jsonrpc': '2.0',
          'id': body['id'],
          'error': <String, dynamic>{
            'code': -32601,
            'message': 'Method not found',
          },
        }),
        200,
      );
    }));

    await expectLater(
      client.call('Metodo.Inexistente'),
      throwsA(
        isA<KodiBridgeException>().having(
          (error) => error.code,
          'code',
          '-32601',
        ),
      ),
    );
  });
}
