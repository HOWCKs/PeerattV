import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/models/m3u_channel.dart';
import 'package:peerattv/services/m3u_parser_service.dart';

void main() {
  group('M3uParserService', () {
    test('parse de playlist básica com atributos', () {
      const content = '''
#EXTM3U url-tvg="https://exemplo.com/epg.xml.gz"
#EXTINF:-1 tvg-id="Globo.br" tvg-name="Globo" tvg-logo="https://exemplo.com/globo.png" group-title="Abertos",Globo HD
https://exemplo.com/globo.m3u8
#EXTINF:-1 tvg-id="SBT.br" group-title="Abertos",SBT
https://exemplo.com/sbt.m3u8
''';
      final result = M3uParserService.parse(
        content,
        playlistId: 'p1',
        playlistName: 'Teste',
      );

      expect(result.channels.length, 2);
      expect(result.epgUrl, 'https://exemplo.com/epg.xml.gz');

      final globo = result.channels[0];
      expect(globo.name, 'Globo HD');
      expect(globo.tvgId, 'Globo.br');
      expect(globo.logo, 'https://exemplo.com/globo.png');
      expect(globo.group, 'Abertos');
      expect(globo.url, 'https://exemplo.com/globo.m3u8');
      expect(globo.playlistId, 'p1');
      expect(globo.playlistName, 'Teste');
    });

    test('nome com vírgula entre aspas não quebra o parse', () {
      const content = '''
#EXTINF:-1 tvg-logo="https://a.com/x.png" group-title="Notícias",Canal, O Canal
https://exemplo.com/canal.m3u8
''';
      final result = M3uParserService.parse(content, playlistId: 'p', playlistName: 'T');
      expect(result.channels.length, 1);
      expect(result.channels[0].name, 'Canal, O Canal');
      expect(result.channels[0].group, 'Notícias');
    });

    test('EXTGRP define grupo da entrada seguinte', () {
      const content = '''
#EXTM3U
#EXTGRP:Esportes
#EXTINF:-1,SportTV
https://exemplo.com/sport.m3u8
#EXTINF:-1,Sem grupo
https://exemplo.com/x.m3u8
''';
      final result = M3uParserService.parse(content, playlistId: 'p', playlistName: 'T');
      expect(result.channels[0].group, 'Esportes');
      expect(result.channels[1].group, isNull);
    });

    test('EXTVLCOPT captura user-agent e referrer', () {
      const content = '''
#EXTINF:-1,Protegido
#EXTVLCOPT:http-user-agent=MeuAgent/1.0
#EXTVLCOPT:http-referrer=https://origem.com
https://exemplo.com/protegido.m3u8
''';
      final result = M3uParserService.parse(content, playlistId: 'p', playlistName: 'T');
      expect(result.channels[0].userAgent, 'MeuAgent/1.0');
      expect(result.channels[0].referrer, 'https://origem.com');
    });

    test('URLs não-http são ignoradas e contabilizadas', () {
      const content = '''
#EXTINF:-1,RTMP
rtmp://servidor.com/live
#EXTINF:-1,OK
https://exemplo.com/ok.m3u8
#EXTINF:-1,Sem URL
''';
      final result = M3uParserService.parse(content, playlistId: 'p', playlistName: 'T');
      expect(result.channels.length, 1);
      expect(result.channels[0].name, 'OK');
      expect(result.ignoredEntries, 2);
    });

    test('atributos sem aspas (lista malformada)', () {
      const content = '''
#EXTINF:-1 tvg-id=Band.br tvg-logo=https://a.com/b.png group-title=Abertos,Band
https://exemplo.com/band.m3u8
''';
      final result = M3uParserService.parse(content, playlistId: 'p', playlistName: 'T');
      expect(result.channels.length, 1);
      expect(result.channels[0].tvgId, 'Band.br');
      expect(result.channels[0].logo, 'https://a.com/b.png');
      expect(result.channels[0].group, 'Abertos');
    });

    test('HTML retorna lista vazia', () {
      const content = '<!doctype html><html><body>404</body></html>';
      final result = M3uParserService.parse(content, playlistId: 'p', playlistName: 'T');
      expect(result.channels, isEmpty);
    });

    test('KODIPROP e comentários são ignorados sem quebrar', () {
      const content = '''
#EXTM3U
#KODIPROP:inputstream=inputstream.adaptive
#KODIPROP:inputstream.adaptive.manifest_type=hls
#EXTINF:-1,Com Kodi Props
#KODIPROP:inputstream.adaptive.license_type=clearkey
https://exemplo.com/drm.m3u8
''';
      final result = M3uParserService.parse(content, playlistId: 'p', playlistName: 'T');
      expect(result.channels.length, 1);
      expect(result.channels[0].name, 'Com Kodi Props');
    });

    test('ids estáveis para o mesmo canal', () {
      const content = '''
#EXTINF:-1,Canal X
https://exemplo.com/x.m3u8
''';
      final a = M3uParserService.parse(content, playlistId: 'p', playlistName: 'T');
      final b = M3uParserService.parse(content, playlistId: 'p', playlistName: 'T');
      expect(a.channels[0].id, b.channels[0].id);
    });

    test('looksLikeM3u detecta conteúdo válido', () {
      expect(M3uParserService.looksLikeM3u('#EXTM3U\n'), isTrue);
      expect(M3uParserService.looksLikeM3u('#EXTINF:-1,X\nhttp://a'), isTrue);
      expect(M3uParserService.looksLikeM3u('{"addons": []}'), isFalse);
      expect(M3uParserService.looksLikeHtml('<html>'), isTrue);
    });

    test('hash estável é determinístico entre chamadas', () {
      expect(
        M3uChannel.stableHash('playlist|nome|url'),
        M3uChannel.stableHash('playlist|nome|url'),
      );
      expect(
        M3uChannel.stableHash('a'),
        isNot(M3uChannel.stableHash('b')),
      );
    });
  });
}
