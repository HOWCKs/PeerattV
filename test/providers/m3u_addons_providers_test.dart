import 'package:flutter_test/flutter_test.dart';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peerattv/models/addon.dart';
import 'package:peerattv/providers/m3u_playlist_provider.dart';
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

}
