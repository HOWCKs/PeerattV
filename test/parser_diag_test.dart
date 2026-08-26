/// Teste de diagnóstico temporário: nunca falha; imprime os resultados do
/// parser como comandos de annotation do GitHub Actions (legíveis via API).
import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/services/m3u_parser_service.dart';

void main() {
  test('DIAG parser', () {
    final sb = StringBuffer();

    void check(String tag, Object? got, Object? want) {
      final ok = got.toString() == want.toString();
      sb.write('$tag:${ok ? 'OK' : 'FAIL[got=$got]'} ');
    }

    // T1 básica
    const t1 = '''
#EXTM3U url-tvg="https://exemplo.com/epg.xml.gz"
#EXTINF:-1 tvg-id="Globo.br" tvg-name="Globo" tvg-logo="https://exemplo.com/globo.png" group-title="Abertos",Globo HD
https://exemplo.com/globo.m3u8
#EXTINF:-1 tvg-id="SBT.br" group-title="Abertos",SBT
https://exemplo.com/sbt.m3u8
''';
    final r1 = M3uParserService.parse(t1, playlistId: 'p1', playlistName: 'Teste');
    check('T1n', r1.channels.length, 2);
    check('T1name', r1.channels.firstOrNull?.name, 'Globo HD');
    check('T1tvg', r1.channels.firstOrNull?.tvgId, 'Globo.br');
    check('T1logo', r1.channels.firstOrNull?.logo, 'https://exemplo.com/globo.png');
    check('T1grp', r1.channels.firstOrNull?.group, 'Abertos');
    check('T1epg', r1.epgUrl, 'https://exemplo.com/epg.xml.gz');
    check('T1ign', r1.ignoredEntries, 0);
    check('T1name2', r1.channels.length > 1 ? r1.channels[1].name : '?', 'SBT');

    // T2 vírgula entre aspas
    const t2 = '''
#EXTINF:-1 tvg-logo="https://a.com/x.png" group-title="Notícias",Canal, O Canal
https://exemplo.com/canal.m3u8
''';
    final r2 = M3uParserService.parse(t2, playlistId: 'p', playlistName: 'T');
    check('T2n', r2.channels.length, 1);
    check('T2name', r2.channels.firstOrNull?.name, 'Canal, O Canal');
    check('T2grp', r2.channels.firstOrNull?.group, 'Notícias');

    // T3 EXTGRP
    const t3 = '''
#EXTM3U
#EXTGRP:Esportes
#EXTINF:-1,SportTV
https://exemplo.com/sport.m3u8
#EXTINF:-1,Sem grupo
https://exemplo.com/x.m3u8
''';
    final r3 = M3uParserService.parse(t3, playlistId: 'p', playlistName: 'T');
    check('T3g0', r3.channels.firstOrNull?.group, 'Esportes');
    check('T3g1', r3.channels.length > 1 ? r3.channels[1].group : '?', null);

    // T4 EXTVLCOPT
    const t4 = '''
#EXTINF:-1,Protegido
#EXTVLCOPT:http-user-agent=MeuAgent/1.0
#EXTVLCOPT:http-referrer=https://origem.com
https://exemplo.com/protegido.m3u8
''';
    final r4 = M3uParserService.parse(t4, playlistId: 'p', playlistName: 'T');
    check('T4ua', r4.channels.firstOrNull?.userAgent, 'MeuAgent/1.0');
    check('T4ref', r4.channels.firstOrNull?.referrer, 'https://origem.com');

    // T5 não-http
    const t5 = '''
#EXTINF:-1,RTMP
rtmp://servidor.com/live
#EXTINF:-1,OK
https://exemplo.com/ok.m3u8
#EXTINF:-1,Sem URL
''';
    final r5 = M3uParserService.parse(t5, playlistId: 'p', playlistName: 'T');
    check('T5n', r5.channels.length, 1);
    check('T5name', r5.channels.firstOrNull?.name, 'OK');
    check('T5ign', r5.ignoredEntries, 2);

    // T6 sem aspas
    const t6 = '''
#EXTINF:-1 tvg-id=Band.br tvg-logo=https://a.com/b.png group-title=Abertos,Band
https://exemplo.com/band.m3u8
''';
    final r6 = M3uParserService.parse(t6, playlistId: 'p', playlistName: 'T');
    check('T6id', r6.channels.firstOrNull?.tvgId, 'Band.br');
    check('T6logo', r6.channels.firstOrNull?.logo, 'https://a.com/b.png');
    check('T6grp', r6.channels.firstOrNull?.group, 'Abertos');
    check('T6name', r6.channels.firstOrNull?.name, 'Band');

    // T7 HTML
    final r7 = M3uParserService.parse(
        '<!doctype html><html><body>404</body></html>', playlistId: 'p', playlistName: 'T');
    check('T7n', r7.channels.length, 0);

    // T8 KODIPROP
    const t8 = '''
#EXTM3U
#KODIPROP:inputstream=inputstream.adaptive
#EXTINF:-1,Com Kodi Props
#KODIPROP:inputstream.adaptive.license_type=clearkey
https://exemplo.com/drm.m3u8
''';
    final r8 = M3uParserService.parse(t8, playlistId: 'p', playlistName: 'T');
    check('T8n', r8.channels.length, 1);
    check('T8name', r8.channels.firstOrNull?.name, 'Com Kodi Props');

    final diag = sb.toString();
    // Quebra em partes de ~250 chars para respeitar limite de annotation.
    for (var i = 0; i < diag.length; i += 250) {
      final part = diag.substring(i, i + 250 > diag.length ? diag.length : i + 250);
      // ignore: avoid_print
      print('::error::DIAG $part');
    }
    expect(true, isTrue);
  });
}

extension _First<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
