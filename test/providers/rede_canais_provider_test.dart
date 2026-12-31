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
    final provider = RedeCanaisProvider(
      service: RedeCanaisService(client: client),
    );

    await provider.loadChannels();

    expect(provider.state, RedeCanaisLoadState.loaded);
    expect(provider.channels, hasLength(2));
    provider.setSearchQuery('sbt');
    expect(provider.filteredChannels, hasLength(1));
    expect(provider.filteredChannels.single.name, 'SBT');
    provider.clearSearch();
    expect(provider.filteredChannels, hasLength(2));
  });
}
