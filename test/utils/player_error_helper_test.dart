import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/utils/player_error_helper.dart';

void main() {
  group('friendlyPlayerError', () {
    test('Source error (o caso do print) vira explicação acionável', () {
      final msg = friendlyPlayerError(
          'Video player had error N.u: Source error, null, null');
      expect(msg, contains('servidor recusou ou não entregou'));
      expect(msg.toLowerCase(), contains('user-agent'));
    });

    test('bloqueio de cleartext é reconhecido', () {
      final msg = friendlyPlayerError(
          'Cleartext HTTP traffic to host not permitted');
      expect(msg, contains('HTTP puro'));
    });

    test('erros de rede e códigos HTTP', () {
      expect(friendlyPlayerError('Response headers: 403 Forbidden'),
          contains('403'));
      expect(friendlyPlayerError('HttpDataSourceException 404'),
          contains('404'));
      expect(friendlyPlayerError('Unable to connect to server'),
          contains('conectar'));
    });

    test('DRM e codec têm mensagens próprias', () {
      expect(friendlyPlayerError('Widevine DRM error'), contains('DRM'));
      expect(friendlyPlayerError('Video codec HEVC not supported'),
          contains('não suportado pelo aparelho'));
    });

    test('fallback genérico', () {
      expect(friendlyPlayerError('whatever xyz'), isNotEmpty);
    });
  });

  group('compactTechnicalDetail', () {
    test('mantém textos curtos', () {
      expect(compactTechnicalDetail('abc'), 'abc');
    });

    test('trunca textos longos com reticências', () {
      final long = 'x' * 500;
      final out = compactTechnicalDetail(long);
      expect(out.length, 161);
      expect(out.endsWith('…'), isTrue);
    });
  });
}
