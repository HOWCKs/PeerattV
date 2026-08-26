import 'package:flutter_test/flutter_test.dart';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peerattv/models/addon.dart';
import 'package:peerattv/providers/addon_provider.dart';
import 'package:peerattv/providers/m3u_playlist_provider.dart';
import 'package:peerattv/services/addon_service.dart';
import 'package:peerattv/services/m3u_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _m3uContent = '''
#EXTM3U url-tvg="https://epg.exemplo.com/guia.xml"
#EXTINF:-1 tvg-logo="https://a.com/g.png" group-title="Abertos",Globo
https://stream.exemplo.com/globo.m3u8
#EXTINF:-1 group-title="Notícias",CNN
https://stream.exemplo.com/cnn.m3u8
''';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('M3uPlaylistProvider', () {
    test('addPlaylist baixa, parseia e cacheia os canais', () async {
      final provider = M3uPlaylistProvider(
        service: M3uService(
          client: MockClient((request) async =>
              http.Response.bytes(utf8.encode(_m3uContent), 200)),
        ),
      );
      await provider.loadPlaylists();

      final playlist = await provider.addPlaylist(name: 'Teste', url: 'https://x.com/l.m3u');

      expect(playlist, isNotNull);
      expect(playlist!.channelCount, 2);
      expect(provider.channelsFor(playlist.id).length, 2);
      expect(provider.combinedChannels.length, 2);
      expect(provider.playlists.first.epgUrl, 'https://epg.exemplo.com/guia.xml');
      expect(provider.availableGroups, containsAll(['Abertos', 'Notícias']));
    });

    test('URL com erro HTTP registra lastError e mantém a lista', () async {
      final provider = M3uPlaylistProvider(
        service: M3uService(
          client: MockClient((request) async => http.Response.bytes(utf8.encode('not found'), 404)),
        ),
      );
      await provider.loadPlaylists();

      final playlist = await provider.addPlaylist(name: 'Falha', url: 'https://x.com/l.m3u');

      expect(playlist, isNotNull);
      expect(playlist!.lastError, isNotNull);
      expect(provider.playlists.first.channelCount, 0);
    });

    test('enable/disable afeta combinedChannels', () async {
      final provider = M3uPlaylistProvider(
        service: M3uService(
          client: MockClient((request) async => http.Response.bytes(utf8.encode(_m3uContent), 200)),
        ),
      );
      await provider.loadPlaylists();
      final playlist = await provider.addPlaylist(name: 'Teste', url: 'https://x.com/l.m3u');
      expect(provider.combinedChannels.length, 2);

      await provider.setEnabled(playlist!.id, false);
      expect(provider.combinedChannels, isEmpty);

      await provider.setEnabled(playlist.id, true);
      expect(provider.combinedChannels.length, 2);
    });

    test('removePlaylist limpa lista e canais', () async {
      final provider = M3uPlaylistProvider(
        service: M3uService(
          client: MockClient((request) async => http.Response.bytes(utf8.encode(_m3uContent), 200)),
        ),
      );
      await provider.loadPlaylists();
      final playlist = await provider.addPlaylist(name: 'Teste', url: 'https://x.com/l.m3u');

      await provider.removePlaylist(playlist!.id);
      expect(provider.playlists, isEmpty);
      expect(provider.combinedChannels, isEmpty);
    });

    test('upsertFromAddon cria lista vinculada ao add-on', () async {
      final provider = M3uPlaylistProvider(
        service: M3uService(
          client: MockClient((request) async => http.Response.bytes(utf8.encode(_m3uContent), 200)),
        ),
      );
      await provider.loadPlaylists();

      final addon = Addon(
        id: 'vikings.tv',
        name: 'Vikings TV',
        type: AddonType.playlist,
        url: 'https://x.com/vikings.m3u',
        repoId: 'r',
        repoName: 'R',
      );
      await provider.upsertFromAddon(addon);

      final playlist = provider.playlistById('addon:vikings.tv');
      expect(playlist, isNotNull);
      expect(playlist!.isFromAddon, isTrue);
      expect(playlist.enabled, isTrue);

      // Desabilitar o add-on desabilita a lista.
      await provider.upsertFromAddon(addon.copyWith(enabled: false));
      expect(provider.playlistById('addon:vikings.tv')!.enabled, isFalse);

      // Remoção via desinstalação.
      await provider.removeAddonPlaylist('vikings.tv');
      expect(provider.playlistById('addon:vikings.tv'), isNull);
    });
  });

  group('AddonProvider', () {
    test('install/uninstall/toggle de add-on com persistência', () async {
      final provider = AddonProvider(
        service: AddonService(
          m3uService: M3uService(
            client: MockClient((request) async => http.Response.bytes(utf8.encode(_m3uContent), 200)),
          ),
        ),
      );
      await provider.load();
      expect(provider.installed, isEmpty);

      final addon = Addon(
        id: 'org.iptv.br',
        name: 'IPTV Org — Brasil',
        type: AddonType.playlist,
        url: 'https://iptv-org.github.io/iptv/countries/br.m3u',
        repoId: 'peerattv.catalog',
        repoName: 'Catálogo PeerattV',
      );
      await provider.installAddon(addon);
      expect(provider.isInstalled('org.iptv.br'), isTrue);
      expect(provider.availableCatalog.any((e) => e.id == 'org.iptv.br'), isFalse);

      await provider.setAddonEnabled('org.iptv.br', false);
      expect(provider.byId('org.iptv.br')!.enabled, isFalse);

      await provider.uninstallAddon('org.iptv.br');
      expect(provider.isInstalled('org.iptv.br'), isFalse);
    });

    test('addRepo com manifest JSON válido registra repositório', () async {
      const manifest = '''
{
  "repository": {"id": "repo-vikings", "name": "Vikings Repo", "author": "comunidade", "version": "1.0.0"},
  "addons": [
    {"id": "vikings.tv", "name": "Vikings TV", "type": "playlist", "url": "https://x.com/vikings.m3u", "icon": "https://x.com/icon.png", "description": "Lista principal"},
    {"id": "vikings.epg", "name": "Vikings EPG", "type": "epg", "url": "https://x.com/epg.xml.gz"}
  ]
}
''';
      final provider = AddonProvider(
        service: AddonService(
          m3uService: M3uService(
            client: MockClient((request) async {
              if (request.url.toString().contains('addons.json')) {
                return http.Response.bytes(utf8.encode(manifest), 200);
              }
              return http.Response.bytes(utf8.encode(_m3uContent), 200);
            }),
          ),
        ),
      );
      await provider.load();

      final addons = await provider.addRepo('https://raw.github.com/v/addons.json');
      expect(addons.length, 2);
      expect(addons[0].id, 'vikings.tv');
      expect(addons[0].repoId, 'repo-vikings');
      expect(addons[1].type, AddonType.epg);
      expect(provider.repos.first.name, 'Vikings Repo');
    });

    test('addRepo com M3U direto cria add-on único', () async {
      final provider = AddonProvider(
        service: AddonService(
          m3uService: M3uService(
            client: MockClient((request) async => http.Response.bytes(utf8.encode(_m3uContent), 200)),
          ),
        ),
      );
      await provider.load();

      final addons = await provider.addRepo('https://x.com/minhalista.m3u', name: 'Minha Lista');
      expect(addons.length, 1);
      expect(addons[0].type, AddonType.playlist);
      expect(addons[0].name, 'Minha Lista');
      expect(provider.repos.length, 1);
    });

    test('addRepo com URL inválida retorna vazio e lastError', () async {
      final provider = AddonProvider(
        service: AddonService(
          m3uService: M3uService(
            client: MockClient((request) async => http.Response.bytes(utf8.encode('<html>404</html>'), 200)),
          ),
        ),
      );
      await provider.load();

      final addons = await provider.addRepo('https://x.com/pagina.html');
      expect(addons, isEmpty);
      expect(provider.lastError, isNotNull);
    });

    test('addRepo/refreshRepo expõem o conteúdo do repositório', () async {
      const manifest = '{"repository": {"id": "repo-vikings", "name": "Vikings Repo"},'
          '"addons": ['
          '{"id": "vikings.tv", "name": "Vikings TV", "type": "playlist", "url": "https://x.com/vikings.m3u"},'
          '{"id": "vikings.epg", "name": "Vikings EPG", "type": "epg", "url": "https://x.com/epg.xml.gz"}]}';
      final provider = AddonProvider(
        service: AddonService(
          m3uService: M3uService(
            client: MockClient((request) async {
              if (request.url.toString().contains('addons.json')) {
                return http.Response.bytes(utf8.encode(manifest), 200);
              }
              return http.Response.bytes(utf8.encode(_m3uContent), 200);
            }),
          ),
        ),
      );
      await provider.load();
      expect(provider.addonsForRepo('repo-vikings'), isEmpty);

      await provider.addRepo('https://raw.github.com/v/addons.json');
      final repoId = provider.repos.first.id;
      expect(provider.addonsForRepo(repoId).length, 2);

      await provider.refreshRepo(repoId);
      expect(provider.addonsForRepo(repoId).length, 2);

      await provider.removeRepo(repoId);
      expect(provider.addonsForRepo(repoId), isEmpty);
    });

    test('removeRepo desinstala add-ons do repositório', () async {
      final provider = AddonProvider(
        service: AddonService(
          m3uService: M3uService(
            client: MockClient((request) async => http.Response.bytes(utf8.encode(_m3uContent), 200)),
          ),
        ),
      );
      await provider.load();

      await provider.installAddon(Addon(
        id: 'x.tv',
        name: 'X TV',
        type: AddonType.playlist,
        url: 'https://x.com/x.m3u',
        repoId: 'repo-x',
        repoName: 'X',
      ));
      await provider.addRepo('https://x.com/minhalista.m3u', name: 'Minha Lista');

      final repoId = provider.repos.first.id;
      await provider.removeRepo(repoId);
      expect(provider.repos, isEmpty);
    });
  });
}
