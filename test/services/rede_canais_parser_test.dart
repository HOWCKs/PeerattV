import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/services/rede_canais_parser.dart';

void main() {
  final catalogUri = Uri.parse('https://www.redecanais.am/canais-de-tv/');

  test('parseCatalog extrai canais, logos, números e remove duplicados', () {
    const html = '''
      <a href="/canais-de-tv/assistir-band-ao-vivo.html">
        <img src="/assets/band.jpg" alt="Band">
        <span>001 AssistindoBand</span>
      </a>
      <a href="https://www.redecanais.am/canais-de-tv/assistir-band-ao-vivo.html">
        <img src="/assets/band.jpg" alt="Band">
      </a>
      <a href="/canais-de-tv/assistir-sbt-ao-vivo.html">
        <img src="https://www.redecanais.am/assets/sbt.jpg" alt="SBT">
        <span>068 AssistindoSBT</span>
      </a>
      <a href="https://example.com/assistir-outro.html">Não incluir</a>
    ''';

    final channels = RedeCanaisParser.parseCatalog(html, catalogUri);

    expect(channels, hasLength(2));
    expect(channels[0].name, 'Band');
    expect(channels[0].number, '001');
    expect(channels[0].logoUrl, 'https://www.redecanais.am/assets/band.jpg');
    expect(channels[1].name, 'SBT');
    expect(channels[1].number, '068');
  });

  test('parseCatalog preserva apenas metadados de categoria explícitos', () {
    const html = '''
      <a data-category="Esportes" href="/canais-de-tv/assistir-band-sports.html">
        <img alt="Band Sports">
      </a>
      <a href="/canais-de-tv/assistir-globo.html">
        <img alt="Globo">
      </a>
    ''';

    final channels = RedeCanaisParser.parseCatalog(html, catalogUri);

    expect(channels[0].category, 'Esportes');
    expect(channels[0].hasKnownCategory, isTrue);
    expect(channels[1].category, isNull);
    expect(channels[1].hasKnownCategory, isFalse);
  });

  test('parseCatalog aceita HLS somente com marcação explícita de autorização', () {
    final channels = RedeCanaisParser.parseCatalog(
      '''
      <a data-authorized-hls="/live/band.m3u8"
         href="/canais-de-tv/assistir-band.html">
        <img alt="Band">
      </a>
      <a data-hls="/live/other.m3u8"
         href="/canais-de-tv/assistir-other.html">
        <img alt="Other">
      </a>
      ''',
      catalogUri,
    );

    expect(channels[0].authorizedHlsUrl,
        'https://www.redecanais.am/live/band.m3u8');
    expect(channels[1].authorizedHlsUrl, isNull);
  });

  test('findStreamUrls encontra HLS absoluto, escapado e relativo', () {
    const html = r'''
      <script>
        const a = "https:\/\/cdn.example.com\/live\/canal.m3u8?token=abc";
        const b = '/live/outro.m3u8';
      </script>
      <video src="https://cdn.example.com/live/terceiro.m3u8"></video>
    ''';

    final urls = RedeCanaisParser.findStreamUrls(html, catalogUri);

    expect(urls, contains('https://cdn.example.com/live/canal.m3u8?token=abc'));
    expect(urls, contains('https://www.redecanais.am/live/outro.m3u8'));
    expect(urls, contains('https://cdn.example.com/live/terceiro.m3u8'));
  });

  test('findStreamUrls não inventa URL quando não há stream', () {
    final urls = RedeCanaisParser.findStreamUrls(
      '<html><body>Carregando...</body></html>',
      catalogUri,
    );

    expect(urls, isEmpty);
  });
}
