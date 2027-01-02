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

  test('fetchStream não usa HLS descoberto sem autorização', () async {
    var requests = 0;
    final client = MockClient((request) async {
      requests++;
      return http.Response(
        '<script>const url = "https://cdn.example.com/live/band.m3u8";</script>',
        200,
      );
    });
    final service = RedeCanaisService(client: client);
    const channel = RedeCanaisChannel(
      id: '/canais-de-tv/assistir-band-ao-vivo.html',
      name: 'Band',
      pageUrl: 'https://www.redecanais.am/canais-de-tv/assistir-band-ao-vivo.html',
    );

    final stream = await service.fetchStream(channel);

    expect(stream, isNull);
    expect(requests, 0);
    service.dispose();
  });

  test('fetchStream usa somente uma URL HLS explícitamente autorizada', () async {
    final service = RedeCanaisService(client: MockClient((request) async {
      throw StateError('A reprodução autorizada não deve baixar a página');
    }));
    const channel = RedeCanaisChannel(
      id: '/canais-de-tv/assistir-band-ao-vivo.html',
      name: 'Band',
      pageUrl: 'https://www.redecanais.am/canais-de-tv/assistir-band-ao-vivo.html',
      authorizedHlsUrl: 'https://cdn.example.com/live/band.m3u8?token=authorized',
    );

    final stream = await service.fetchStream(channel);

    expect(stream?.url, channel.authorizedHlsUrl);
    expect(stream?.referrer, channel.pageUrl);
    service.dispose();
  });

  test('fetchStream rejeita uma URL authorized que não é HLS HTTP', () async {
    final service = RedeCanaisService(client: MockClient((request) async {
      return http.Response('', 200);
    }));
    const channel = RedeCanaisChannel(
      id: 'band',
      name: 'Band',
      pageUrl: 'https://www.redecanais.am/canais-de-tv/assistir-band.html',
      authorizedHlsUrl: 'https://cdn.example.com/live/band.mp4',
    );

    expect(await service.fetchStream(channel), isNull);
    service.dispose();
  });
}
