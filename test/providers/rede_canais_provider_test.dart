import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peerattv/providers/rede_canais_provider.dart';
import 'package:peerattv/services/rede_canais_service.dart';

void main() {
  test('provider carrega e filtra os canais por busca', () async {
    final client = MockClient((request) async => http.Response('''
      <a href="/canais-de-tv/assistir-band-ao-vivo.html">
        <img alt="Band"><span>001 AssistindoBand</span>
      </a>
      <a href="/canais-de-tv/assistir-sbt-ao-vivo.html">
        <img alt="SBT"><span>068 AssistindoSBT</span>
      </a>
    ''', 200));
    final service = RedeCanaisService(client: client);
    addTearDown(service.dispose);
    final provider = RedeCanaisProvider(service: service);

    await provider.loadChannels();

    expect(provider.state, RedeCanaisLoadState.loaded);
    expect(provider.channels, hasLength(2));
    provider.setSearchQuery('sbt');
    expect(provider.filteredChannels, hasLength(1));
    expect(provider.filteredChannels.single.name, 'SBT');
    provider.clearSearch();
    expect(provider.filteredChannels, hasLength(2));
  });

  test('provider filtra somente por categorias explicitamente publicadas', () async {
    final service = RedeCanaisService(
      client: MockClient((request) async => http.Response('''
        <a data-category="Esportes" href="/canais-de-tv/assistir-band-sports.html">
          <img alt="Band Sports"><span>002 AssistindoBand Sports</span>
        </a>
        <a data-category="Notícias" href="/canais-de-tv/assistir-band-news.html">
          <img alt="Band News"><span>003 AssistindoBand News</span>
        </a>
        <a href="/canais-de-tv/assistir-globo.html">
          <img alt="Globo"><span>043 AssistindoGlobo</span>
        </a>
      ''', 200)),
    );
    addTearDown(service.dispose);
    final provider = RedeCanaisProvider(service: service);

    await provider.loadChannels();

    expect(provider.channels, hasLength(3));
    expect(
      provider.availableCategories,
      containsAll(['Esportes', 'Notícias', RedeCanaisProvider.uncategorizedCategory]),
    );

    provider.setCategory('Esportes');
    expect(provider.filteredChannels, hasLength(1));
    expect(provider.filteredChannels.single.name, 'Band Sports');

    provider.setCategory(RedeCanaisProvider.uncategorizedCategory);
    expect(provider.filteredChannels, hasLength(1));
    expect(provider.filteredChannels.single.name, 'Globo');

    provider.clearFilters();
    expect(provider.selectedCategory, isNull);
    expect(provider.filteredChannels, hasLength(3));
  });
}
