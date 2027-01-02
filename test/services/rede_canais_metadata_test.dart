import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peerattv/models/rede_canais_channel.dart';
import 'package:peerattv/providers/rede_canais_provider.dart';
import 'package:peerattv/services/rede_canais_parser.dart';
import 'package:peerattv/services/rede_canais_snapshot.dart';
import 'package:peerattv/services/rede_canais_service.dart';

void main() {
  test('snapshot preserves searchable metadata without streams', () {
    const source = '''
      [{
        "id": "/canais-de-tv/assistir-bora.html",
        "name": "Bora Filmes",
        "number": "001",
        "category": "Filmes / Séries",
        "description": "Filmes, séries e documentários",
        "logoUrl": "https://www.redecanais.am/bora.jpg",
        "pageUrl": "https://www.redecanais.am/canais-de-tv/assistir-bora.html",
        "etv": "bora",
        "iframeUrl": "https://www.redecanais.am/player?etv=bora",
        "verified": true
      }]
    ''';

    final channels = parseRedeCanaisSnapshot(source);

    expect(channels, hasLength(1));
    expect(channels.single.category, 'Filmes / Séries');
    expect(channels.single.description, contains('documentários'));
    expect(channels.single.searchableText, contains('filmes / series'));
    expect(channels.single.searchableText, contains('documentarios'));
    expect(channels.single.iframeUrl, contains('etv=bora'));
    expect(channels.single.authorizedHlsUrl, isNull);
  });

  test('parser reads only explicitly published metadata', () {
    final channels = RedeCanaisParser.parseCatalog(
      '''
      <a href="/canais-de-tv/assistir-bora.html"
         data-description="Filmes e séries"
         data-etv="bora"
         data-player-url="/player3/live.php?etv=bora">
        <img alt="Bora Filmes"><span>001 Bora Filmes</span>
      </a>
      ''',
      Uri.parse('https://www.redecanais.am/canais-de-tv/'),
    );

    expect(channels, hasLength(1));
    expect(channels.single.description, 'Filmes e séries');
    expect(channels.single.etv, 'bora');
    expect(
      channels.single.iframeUrl,
      'https://www.redecanais.am/player3/live.php?etv=bora',
    );
  });

  test('provider searches name, category and description with accents', () async {
    final snapshot = <RedeCanaisChannel>[
      RedeCanaisChannel(
        id: '/canais-de-tv/assistir-bora.html',
        name: 'Bora Filmes',
        number: '001',
        category: 'Filmes / Séries',
        description: 'Filmes, séries e curtas',
        pageUrl: 'https://www.redecanais.am/canais-de-tv/assistir-bora.html',
        etv: 'bora',
        iframeUrl: 'https://www.redecanais.am/player3/live.php?etv=bora',
      ),
      RedeCanaisChannel(
        id: '/canais-de-tv/assistir-local.html',
        name: 'Canal Local',
        number: '002',
        category: 'Notícias / Institucional',
        description: 'Atualidades do município',
        pageUrl: 'https://www.redecanais.am/canais-de-tv/assistir-local.html',
      ),
    ];
    final service = RedeCanaisService(
      client: MockClient((request) async => http.Response('''
        <a href="/canais-de-tv/assistir-bora.html">
          <img alt="Bora Filmes"><span>001 Bora Filmes</span>
        </a>
      ''', 200)),
    );
    addTearDown(service.dispose);
    final provider = RedeCanaisProvider(
      service: service,
      snapshotLoader: () async => snapshot,
    );

    await provider.loadChannels();

    expect(provider.channels, hasLength(2));
    expect(provider.channels.first.category, 'Filmes / Séries');
    expect(provider.channels.first.description, contains('curtas'));

    provider.setSearchQuery('filmes');
    expect(provider.filteredChannels.single.name, 'Bora Filmes');
    provider.clearSearch();

    provider.setSearchQuery('noticias');
    expect(provider.filteredChannels.single.name, 'Canal Local');
    provider.clearSearch();

    provider.setSearchQuery('atualidades');
    expect(provider.filteredChannels.single.name, 'Canal Local');
    provider.clearSearch();

    provider.setSearchQuery('curtas');
    expect(provider.filteredChannels.single.name, 'Bora Filmes');
  });
}
