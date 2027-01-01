import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/models/rede_canais_channel.dart';
import 'package:peerattv/services/rede_canais_player_url.dart';

void main() {
  const pageUrl =
      'https://www.redecanais.am/canais-de-tv/assistir-band.html';

  test('usa o player oficial e preserva o canal ETV', () {
    const channel = RedeCanaisChannel(
      id: 'band',
      name: 'Band',
      pageUrl: pageUrl,
      iframeUrl:
          'https://www.redecanais.am/canais-de-tv/player3/live.php?etv=band',
    );

    final uri = RedeCanaisPlayerUrl.forChannel(channel);

    expect(uri?.toString(), contains('/player3/live.php?etv=band'));
  });

  test('resolve um iframe relativo na página oficial', () {
    const channel = RedeCanaisChannel(
      id: 'band',
      name: 'Band',
      pageUrl: pageUrl,
      iframeUrl: '/canais-de-tv/player3/live.php?etv=band',
    );

    expect(
      RedeCanaisPlayerUrl.forChannel(channel)?.toString(),
      'https://www.redecanais.am/canais-de-tv/player3/live.php?etv=band',
    );
  });

  test('rejeita domínio externo, HTTP e credenciais na URL', () {
    for (final value in [
      'https://example.com/player.php?etv=band',
      'http://www.redecanais.am/player.php?etv=band',
      'https://user@www.redecanais.am/player.php?etv=band',
    ]) {
      const channel = RedeCanaisChannel(
        id: 'band',
        name: 'Band',
        pageUrl: pageUrl,
      );
      final withPlayer = channel.copyWith(iframeUrl: value);
      expect(RedeCanaisPlayerUrl.forChannel(withPlayer), isNull, reason: value);
    }
  });
}
