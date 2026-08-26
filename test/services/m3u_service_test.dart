import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peerattv/models/addon.dart';
import 'package:peerattv/services/m3u_service.dart';

void main() {
  group('M3uService.normalizeUrl', () {
    test('converte link github.com/blob para raw.githubusercontent.com', () {
      expect(
        M3uService.normalizeUrl(
            'https://github.com/usuario/repo/blob/main/lista.m3u'),
        'https://raw.githubusercontent.com/usuario/repo/main/lista.m3u',
      );
    });

    test('converte link github.com/raw (path) para raw.githubusercontent.com', () {
      expect(
        M3uService.normalizeUrl('https://github.com/usuario/repo/raw/main/addons.json'),
        'https://raw.githubusercontent.com/usuario/repo/main/addons.json',
      );
    });

    test('mantém links raw e externos', () {
      const raw = 'https://raw.githubusercontent.com/usuario/repo/main/lista.m3u';
      expect(M3uService.normalizeUrl(raw), raw);
      expect(
        M3uService.normalizeUrl('https://exemplo.com/listas/tv.m3u8'),
        'https://exemplo.com/listas/tv.m3u8',
      );
    });

    test('página do repo sem blob/raw permanece inalterada', () {
      const page = 'https://github.com/usuario/repo';
      expect(M3uService.normalizeUrl(page), page);
    });

    test('ignora espaços e aceita www', () {
      expect(
        M3uService.normalizeUrl(' https://www.github.com/u/r/blob/master/l.m3u '),
        'https://raw.githubusercontent.com/u/r/master/l.m3u',
      );
    });
  });

  group('M3uService.fetchRepo com addons.xml Kodi', () {
    final fixture = File('test/fixtures/kodi_addons_sample.xml').readAsStringSync();

    test('parseia addons.xml direto e classifica os add-ons', () async {
      final service = M3uService(
        client: MockClient((request) async =>
            http.Response.bytes(utf8.encode(fixture), 200)),
      );
      final result = await service.fetchRepo('https://exemplo.com/fonte/matrix/addons.xml');

      expect(result.ok, isTrue);
      expect(result.addons.length, 3);
      expect(
          result.addons.firstWhere((a) => a.id == 'repository.vikings').type,
          AddonType.repository);
      expect(result.repo!.name, 'Vikings Repo');
    });

    test('descobre addons.xml a partir da fonte raiz (GitHub Pages)', () async {
      final service = M3uService(
        client: MockClient((request) async {
          final url = request.url.toString();
          if (url == 'https://fonte.exemplo.com/addons.xml') {
            return http.Response('<html>not found</html>', 404);
          }
          if (url == 'https://fonte.exemplo.com/matrix/addons.xml') {
            return http.Response.bytes(utf8.encode(fixture), 200);
          }
          return http.Response('<html>not found</html>', 404);
        }),
      );
      final result = await service.fetchRepo('https://fonte.exemplo.com');

      expect(result.ok, isTrue);
      expect(result.addons.length, 3);
      expect(result.repo!.url, 'https://fonte.exemplo.com/matrix/addons.xml');
    });
  });
}
