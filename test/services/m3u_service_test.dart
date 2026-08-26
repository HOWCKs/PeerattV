import 'package:flutter_test/flutter_test.dart';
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
}
