// Teste de diagnóstico temporário (canal: annotations do GitHub Actions).
import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/services/m3u_parser_service.dart';

String _first(List<dynamic> list, String field) {
  if (list.isEmpty) return 'empty';
  final c = list.first as dynamic;
  final v = field == 'name'
      ? c.name
      : field == 'tvgId'
          ? c.tvgId
          : field == 'logo'
              ? c.logo
              : field == 'group'
                  ? c.group
                  : field == 'userAgent'
                      ? c.userAgent
                      : field == 'referrer'
                          ? c.referrer
                          : '?';
  return v == null ? 'null' : v.toString();
}

String _diag() {
  final sb = StringBuffer();

  // T1
  const t1 = '#EXTM3U url-tvg="https://exemplo.com/epg.xml.gz"\n'
      '#EXTINF:-1 tvg-id="Globo.br" tvg-name="Globo" '
      'tvg-logo="https://exemplo.com/globo.png" group-title="Abertos",Globo HD\n'
      'https://exemplo.com/globo.m3u8\n'
      '#EXTINF:-1 tvg-id="SBT.br" group-title="Abertos",SBT\n'
      'https://exemplo.com/sbt.m3u8\n';
  final r1 = M3uParserService.parse(t1, playlistId: 'p1', playlistName: 'Teste');
  void ck(String tag, String got, String want) {
    // ignore: avoid_print
    sb.write('$tag:${got == want ? 'OK' : 'FAIL[g=$got]'} ');
  }

  ck('T1n', '${r1.channels.length}', '2');
  ck('T1name', _first(r1.channels, 'name'), 'Globo HD');
  ck('T1tvg', _first(r1.channels, 'tvgId'), 'Globo.br');
  ck('T1logo', _first(r1.channels, 'logo'), 'https://exemplo.com/globo.png');
  ck('T1grp', _first(r1.channels, 'group'), 'Abertos');
  ck('T1epg', r1.epgUrl ?? 'null', 'https://exemplo.com/epg.xml.gz');
  ck('T1ign', '${r1.ignoredEntries}', '0');
  ck('T1n2', r1.channels.length > 1 ? r1.channels[1].name : 'idx', 'SBT');

  // T2
  const t2 = '#EXTINF:-1 tvg-logo="https://a.com/x.png" '
      'group-title="Notícias",Canal, O Canal\n'
      'https://exemplo.com/canal.m3u8\n';
  final r2 = M3uParserService.parse(t2, playlistId: 'p', playlistName: 'T');
  ck('T2n', '${r2.channels.length}', '1');
  ck('T2name', _first(r2.channels, 'name'), 'Canal, O Canal');
  ck('T2grp', _first(r2.channels, 'group'), 'Notícias');

  // T3
  const t3 = '#EXTM3U\n#EXTGRP:Esportes\n#EXTINF:-1,SportTV\n'
      'https://exemplo.com/sport.m3u8\n#EXTINF:-1,Sem grupo\n'
      'https://exemplo.com/x.m3u8\n';
  final r3 = M3uParserService.parse(t3, playlistId: 'p', playlistName: 'T');
  ck('T3g0', _first(r3.channels, 'group'), 'Esportes');
  ck('T3g1', r3.channels.length > 1 ? (_first([r3.channels[1]], 'group')) : 'idx', 'null');

  // T4
  const t4 = '#EXTINF:-1,Protegido\n#EXTVLCOPT:http-user-agent=MeuAgent/1.0\n'
      '#EXTVLCOPT:http-referrer=https://origem.com\n'
      'https://exemplo.com/protegido.m3u8\n';
  final r4 = M3uParserService.parse(t4, playlistId: 'p', playlistName: 'T');
  ck('T4ua', _first(r4.channels, 'userAgent'), 'MeuAgent/1.0');
  ck('T4ref', _first(r4.channels, 'referrer'), 'https://origem.com');

  // T5
  const t5 = '#EXTINF:-1,RTMP\nrtmp://servidor.com/live\n#EXTINF:-1,OK\n'
      'https://exemplo.com/ok.m3u8\n#EXTINF:-1,Sem URL\n';
  final r5 = M3uParserService.parse(t5, playlistId: 'p', playlistName: 'T');
  ck('T5n', '${r5.channels.length}', '1');
  ck('T5name', _first(r5.channels, 'name'), 'OK');
  ck('T5ign', '${r5.ignoredEntries}', '2');

  // T6
  const t6 = '#EXTINF:-1 tvg-id=Band.br tvg-logo=https://a.com/b.png '
      'group-title=Abertos,Band\nhttps://exemplo.com/band.m3u8\n';
  final r6 = M3uParserService.parse(t6, playlistId: 'p', playlistName: 'T');
  ck('T6id', _first(r6.channels, 'tvgId'), 'Band.br');
  ck('T6logo', _first(r6.channels, 'logo'), 'https://a.com/b.png');
  ck('T6grp', _first(r6.channels, 'group'), 'Abertos');
  ck('T6name', _first(r6.channels, 'name'), 'Band');

  // T7
  final r7 = M3uParserService.parse(
      '<!doctype html><html><body>404</body></html>',
      playlistId: 'p',
      playlistName: 'T');
  ck('T7n', '${r7.channels.length}', '0');

  // T8
  const t8 = '#EXTM3U\n#KODIPROP:inputstream=inputstream.adaptive\n'
      '#EXTINF:-1,Com Kodi Props\n'
      '#KODIPROP:inputstream.adaptive.license_type=clearkey\n'
      'https://exemplo.com/drm.m3u8\n';
  final r8 = M3uParserService.parse(t8, playlistId: 'p', playlistName: 'T');
  ck('T8n', '${r8.channels.length}', '1');
  ck('T8name', _first(r8.channels, 'name'), 'Com Kodi Props');

  return sb.toString();
}

void main() {
  test('DIAG parser', () {
    final diag = _diag();
    for (var i = 0; i < diag.length; i += 240) {
      final end = (i + 240 > diag.length) ? diag.length : i + 240;
      // ignore: avoid_print
      print('::error::DIAG ${diag.substring(i, end)}');
    }
    expect(true, isTrue);
  });
}
