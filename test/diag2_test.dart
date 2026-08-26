// Diagnóstico temporário #2: replica os cenários dos provider tests e
// imprime resultados via annotations do GitHub Actions.
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peerattv/models/addon.dart';
import 'package:peerattv/providers/addon_provider.dart';
import 'package:peerattv/providers/m3u_playlist_provider.dart';
import 'package:peerattv/services/addon_service.dart';
import 'package:peerattv/services/m3u_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const m3uContent = '#EXTM3U url-tvg="https://epg.exemplo.com/guia.xml"\n'
    '#EXTINF:-1 tvg-logo="https://a.com/g.png" group-title="Abertos",Globo\n'
    'https://stream.exemplo.com/globo.m3u8\n'
    '#EXTINF:-1 group-title="Notícias",CNN\n'
    'https://stream.exemplo.com/cnn.m3u8\n';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('DIAG2 providers', () async {
    final sb = StringBuffer();
    void ck(String tag, bool ok, [Object? got]) {
      sb.write('$tag:${ok ? 'OK' : 'FAIL[$got]'} ');
    }

    // P1 addPlaylist
    final p1 = M3uPlaylistProvider(
      service: M3uService(
        client: MockClient((request) async => http.Response(m3uContent, 200)),
      ),
    );
    await p1.loadPlaylists();
    final pl = await p1.addPlaylist(name: 'Teste', url: 'https://x.com/l.m3u');
    ck('P1exists', pl != null);
    ck('P1count', pl?.channelCount == 2, pl?.channelCount);
    ck('P1chans', p1.channelsFor(pl?.id ?? '').length == 2);
    ck('P1comb', p1.combinedChannels.length == 2, p1.combinedChannels.length);
    ck('P1epg', p1.playlists.first.epgUrl == 'https://epg.exemplo.com/guia.xml',
        p1.playlists.first.epgUrl);
    ck('P1groups',
        p1.availableGroups.contains('Abertos') && p1.availableGroups.contains('Notícias'),
        p1.availableGroups);

    // P2 404
    final p2 = M3uPlaylistProvider(
      service: M3uService(
        client: MockClient((request) async => http.Response('not found', 404)),
      ),
    );
    await p2.loadPlaylists();
    final pl2 = await p2.addPlaylist(name: 'Falha', url: 'https://x.com/l.m3u');
    ck('P2err', pl2 != null && pl2.lastError != null, pl2?.lastError);
    ck('P2count', p2.playlists.first.channelCount == 0);

    // P3 toggle
    await p1.setEnabled(pl!.id, false);
    ck('P3off', p1.combinedChannels.isEmpty);
    await p1.setEnabled(pl.id, true);
    ck('P3on', p1.combinedChannels.length == 2);

    // P4 remove
    await p1.removePlaylist(pl.id);
    ck('P4empty', p1.playlists.isEmpty && p1.combinedChannels.isEmpty);

    // P5 addon sync
    final p5 = M3uPlaylistProvider(
      service: M3uService(
        client: MockClient((request) async => http.Response(m3uContent, 200)),
      ),
    );
    await p5.loadPlaylists();
    final addon = Addon(
      id: 'vikings.tv',
      name: 'Vikings TV',
      type: AddonType.playlist,
      url: 'https://x.com/vikings.m3u',
      repoId: 'r',
      repoName: 'R',
    );
    await p5.upsertFromAddon(addon);
    final bp = p5.playlistById('addon:vikings.tv');
    ck('P5created', bp != null && bp.isFromAddon && bp.enabled);
    await p5.upsertFromAddon(addon.copyWith(enabled: false));
    ck('P5disabled', p5.playlistById('addon:vikings.tv')?.enabled == false);
    await p5.removeAddonPlaylist('vikings.tv');
    ck('P5removed', p5.playlistById('addon:vikings.tv') == null);

    // A1 addon install/toggle/uninstall
    final a1 = AddonProvider(
      service: AddonService(
        m3uService: M3uService(
          client: MockClient((request) async => http.Response(m3uContent, 200)),
        ),
      ),
    );
    await a1.load();
    ck('A1empty', a1.installed.isEmpty);
    final addonA = Addon(
      id: 'org.iptv.br',
      name: 'IPTV Org — Brasil',
      type: AddonType.playlist,
      url: 'https://iptv-org.github.io/iptv/countries/br.m3u',
      repoId: 'peerattv.catalog',
      repoName: 'Catálogo PeerattV',
    );
    await a1.installAddon(addonA);
    ck('A1inst', a1.isInstalled('org.iptv.br'));
    ck('A1cat', !a1.availableCatalog.any((e) => e.id == 'org.iptv.br'));
    await a1.setAddonEnabled('org.iptv.br', false);
    ck('A1dis', a1.byId('org.iptv.br')?.enabled == false);
    await a1.uninstallAddon('org.iptv.br');
    ck('A1unin', !a1.isInstalled('org.iptv.br'));

    // A2 manifest JSON
    const manifest = '{"repository": {"id": "repo-vikings", "name": "Vikings Repo", '
        '"author": "comunidade", "version": "1.0.0"}, "addons": ['
        '{"id": "vikings.tv", "name": "Vikings TV", "type": "playlist", '
        '"url": "https://x.com/vikings.m3u", "icon": "https://x.com/icon.png", '
        '"description": "Lista principal"},'
        '{"id": "vikings.epg", "name": "Vikings EPG", "type": "epg", '
        '"url": "https://x.com/epg.xml.gz"}]}';
    final a2 = AddonProvider(
      service: AddonService(
        m3uService: M3uService(
          client: MockClient((request) async {
            if (request.url.toString().contains('addons.json')) {
              return http.Response(manifest, 200);
            }
            return http.Response(m3uContent, 200);
          }),
        ),
      ),
    );
    await a2.load();
    final addons = await a2.addRepo('https://raw.github.com/v/addons.json');
    ck('A2n', addons.length == 2, addons.length);
    ck('A2id', addons.isNotEmpty && addons[0].id == 'vikings.tv');
    ck('A2repo', addons.isNotEmpty && addons[0].repoId == 'repo-vikings');
    ck('A2epg', addons.length > 1 && addons[1].type == AddonType.epg);
    ck('A2name', a2.repos.isNotEmpty && a2.repos.first.name == 'Vikings Repo');

    // A3 M3U direto
    final a3 = AddonProvider(
      service: AddonService(
        m3uService: M3uService(
          client: MockClient((request) async => http.Response(m3uContent, 200)),
        ),
      ),
    );
    await a3.load();
    final addons3 = await a3.addRepo('https://x.com/minhalista.m3u', name: 'Minha Lista');
    ck('A3n', addons3.length == 1, addons3.length);
    ck('A3type', addons3.isNotEmpty && addons3[0].type == AddonType.playlist);
    ck('A3name', addons3.isNotEmpty && addons3[0].name == 'Minha Lista');
    ck('A3repos', a3.repos.length == 1);

    // A4 HTML
    final a4 = AddonProvider(
      service: AddonService(
        m3uService: M3uService(
          client: MockClient((request) async => http.Response('<html>404</html>', 200)),
        ),
      ),
    );
    await a4.load();
    final addons4 = await a4.addRepo('https://x.com/pagina.html');
    ck('A4empty', addons4.isEmpty);
    ck('A4err', a4.lastError != null);

    // A5 removeRepo
    final a5 = AddonProvider(
      service: AddonService(
        m3uService: M3uService(
          client: MockClient((request) async => http.Response(m3uContent, 200)),
        ),
      ),
    );
    await a5.load();
    await a5.installAddon(Addon(
      id: 'x.tv',
      name: 'X TV',
      type: AddonType.playlist,
      url: 'https://x.com/x.m3u',
      repoId: 'repo-x',
      repoName: 'X',
    ));
    await a5.addRepo('https://x.com/minhalista.m3u', name: 'Minha Lista');
    final repoId = a5.repos.first.id;
    await a5.removeRepo(repoId);
    ck('A5rem', a5.repos.isEmpty);

    final diag = sb.toString();
    for (var i = 0; i < diag.length; i += 240) {
      final end = (i + 240 > diag.length) ? diag.length : i + 240;
      // ignore: avoid_print
      print('::error::DIAG2 ${diag.substring(i, end)}');
    }
    expect(true, isTrue);
  });
}
