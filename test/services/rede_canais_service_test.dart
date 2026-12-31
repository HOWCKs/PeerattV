import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peerattv/models/rede_canais_channel.dart';
import 'package:peerattv/services/rede_canais_service.dart';

void main() {
  test('fetchChannels consome o catálogo do site', () async {
    final client = MockClient((request) async {
      expect(request.url.host, 'www.redecanais.am');
      return http.Response('''
        <a href="/canais-de-tv/assistir-band-ao-vivo.html">
          <img src="/assets/band.jpg" alt="Band">
          <span>001 AssistindoBand</span>
        </a>
      ''', 200);
    });
    final service = RedeCanaisService(client: client);

    final channels = await service.fetchChannels();

    expect(channels, hasLength(1));
    expect(channels.single.name, 'Band');
    service.dispose();
  });

  test('fetchStream retorna null quando a página não expõe HLS', () async {
    final client = MockClient((request) async => http.Response('<p>Carregando...</p>', 200));
    final service = RedeCanaisService(client: client);
    const channel = RedeCanaisChannel(
      id: '/canais-de-tv/assistir-band-ao-vivo.html',
      name: 'Band',
      pageUrl: 'https://www.redecanais.am/canais-de-tv/assistir-band-ao-vivo.html',
    );

    final stream = await service.fetchStream(channel);

    expect(stream, isNull);
    service.dispose();
  });

  test('fetchStream monta uma fonte com referrer da página', () async {
    final client = MockClient((request) async => http.Response(
          '<script>const url = "https://cdn.example.com/live/band.m3u8";</script>',
          200,
        ));
    final service = RedeCanaisService(client: client);
    const channel = RedeCanaisChannel(
      id: '/canais-de-tv/assistir-band-ao-vivo.html',
      name: 'Band',
      pageUrl: 'https://www.redecanais.am/canais-de-tv/assistir-band-ao-vivo.html',
    );

    final stream = await service.fetchStream(channel);

    expect(stream?.url, 'https://cdn.example.com/live/band.m3u8');
    expect(stream?.referrer, channel.pageUrl);
    service.dispose();
  });
}
