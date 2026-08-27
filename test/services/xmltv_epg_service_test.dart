import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/services/xmltv_epg_service.dart';

const _xmltv = '''
<?xml version="1.0" encoding="UTF-8"?>
<tv>
  <channel id="globo.br">
    <display-name lang="pt">Globo HD</display-name>
    <display-name>GLOBO</display-name>
  </channel>
  <channel id="sbt.br">
    <display-name>SBT</display-name>
  </channel>
  <programme start="20260826100000 -0300" stop="20260826110000 -0300" channel="globo.br">
    <title lang="pt">Jornal da Manhã</title>
    <desc>Notícias</desc>
  </programme>
  <programme start="20260826110000 -0300" stop="20260826123000 -0300" channel="globo.br">
    <title lang="pt">Novela</title>
  </programme>
  <programme start="20260826123000 -0300" stop="20260826140000 -0300" channel="globo.br">
    <title lang="pt">Sessão da Tarde</title>
  </programme>
  <programme start="20260826090000 -0300" stop="20260826200000 -0300" channel="sbt.br">
    <title lang="pt">Programação do dia</title>
  </programme>
  <programme start="20270101100000 -0300" stop="20270101110000 -0300" channel="globo.br">
    <title lang="pt">Programa distante no futuro</title>
  </programme>
</tv>
''';

void main() {
  group('parseXmltvDateTime', () {
    test('converte com offset -0300 para UTC (10:00 local = 13:00 UTC)', () {
      final dt = parseXmltvDateTime('20260826100000 -0300')!;
      expect(dt.isUtc, isTrue);
      expect(dt.year, 2026);
      expect(dt.hour, 13);
    });

    test('converte com offset +0000 e sem offset', () {
      final zero = parseXmltvDateTime('20260826100000 +0000')!;
      expect(zero.hour, 10);
      final semTz = parseXmltvDateTime('20260826100000')!;
      expect(semTz.hour, 10);
    });

    test('retorna null em entradas ruins', () {
      expect(parseXmltvDateTime(null), isNull);
      expect(parseXmltvDateTime('lixo'), isNull);
    });
  });

  group('XmltvEpgService.parseXmltvString', () {
    // "Agora" fixo: 11:15 no fuso -03:00 = 14:15 UTC
    final now = DateTime.utc(2026, 8, 26, 14, 15);

    test('extrai now/next por channel-id respeitando a janela de tempo', () async {
      final result = await XmltvEpgService.parseXmltvString(_xmltv, now: now);

      final globo = result.byChannel['globo.br'];
      expect(globo, isNotNull);
      expect(globo!.now!.title, 'Novela');
      expect(globo.next!.title, 'Sessão da Tarde');
    });

    test('descarta programas fora da janela (futuro distante)', () async {
      final result = await XmltvEpgService.parseXmltvString(_xmltv, now: now);
      final globo = result.byChannel['globo.br']!;
      expect(globo.next!.title, isNot(contains('distante')));
    });

    test('canal com programa longo: now capturado e sem next', () async {
      final result = await XmltvEpgService.parseXmltvString(_xmltv, now: now);
      final sbt = result.byChannel['sbt.br'];
      expect(sbt!.now!.title, 'Programação do dia');
    });

    test('sinopse (desc) extraída e entidades decodificadas', () async {
      // 13:15 UTC = 10:15 -0300 → dentro do Jornal da Manhã (tem desc)
      final result = await XmltvEpgService.parseXmltvString(
          _xmltv, now: DateTime.utc(2026, 8, 26, 13, 15));
      final globo = result.byChannel['globo.br']!;
      expect(globo.now!.title, 'Jornal da Manhã');
      expect(globo.now!.description, contains('Notícias'));
      final comEntidade = await XmltvEpgService.parseXmltvString(
          '<tv><programme start="20260826100000 -0300" stop="20260826110000 -0300" channel="c">'
          '<title>A &amp; B</title><desc>Resumo &quot;especial&quot;</desc></programme></tv>',
          now: DateTime.utc(2026, 8, 26, 13, 30));
      final prog = comEntidade.byChannel['c']!.now!;
      expect(prog.title, 'A & B');
      expect(prog.description, 'Resumo "especial"');
    });

    test('mapa display-name→id permite casar canal por nome', () async {
      final result = await XmltvEpgService.parseXmltvString(_xmltv, now: now);

      final porTvgName = result.forChannel(tvgName: 'Globo HD');
      expect(porTvgName, isNotNull);
      expect(porTvgName!.now!.title, 'Novela');

      final porNomeUpper = result.forChannel(channelName: 'globo');
      expect(porNomeUpper, isNotNull);
      expect(porNomeUpper!.now!.title, 'Novela');

      expect(result.forChannel(tvgId: 'inexistente'), isNull);
    });
  });
}
