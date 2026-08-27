import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/models/addon.dart';
import 'package:peerattv/models/m3u_playlist.dart';
import 'package:peerattv/services/addon_service.dart';

void main() {
  group('Addon (modelos)', () {
    test('roundtrip JSON de add-on', () {
      final addon = Addon(
        id: 'vikings.tv',
        name: 'Vikings TV',
        type: AddonType.playlist,
        url: 'https://exemplo.com/vikings.m3u',
        epgUrl: 'https://exemplo.com/epg.xml.gz',
        description: 'Lista principal',
        version: '2.0.0',
        repoId: 'repo-vikings',
        repoName: 'Vikings Repo',
        enabled: true,
        installedAt: DateTime(2026, 1, 1),
      );

      final restored = Addon.fromJson(addon.toJson());
      expect(restored.id, addon.id);
      expect(restored.name, addon.name);
      expect(restored.type, AddonType.playlist);
      expect(restored.url, addon.url);
      expect(restored.epgUrl, addon.epgUrl);
      expect(restored.repoId, addon.repoId);
      expect(restored.enabled, isTrue);
    });

    test('roundtrip JSON de repositório', () {
      final repo = AddonRepo(
        id: 'repo-abc',
        name: 'Meu Repo',
        url: 'https://exemplo.com/addons.json',
        author: 'alguém',
        version: '1.2.3',
        addedAt: DateTime(2026, 2, 2),
      );
      final restored = AddonRepo.fromJson(repo.toJson());
      expect(restored.id, repo.id);
      expect(restored.name, repo.name);
      expect(restored.author, repo.author);
      expect(restored.version, repo.version);
    });

    test('copyWith de add-on preserva imutabilidade', () {
      final addon = Addon(
        id: 'a1',
        name: 'Original',
        type: AddonType.playlist,
        url: 'https://a.com/l.m3u',
        repoId: 'r',
        repoName: 'R',
      );
      final disabled = addon.copyWith(enabled: false);
      expect(addon.enabled, isTrue);
      expect(disabled.enabled, isFalse);
      expect(disabled.id, addon.id);
    });
  });

  group('M3uPlaylist (modelo)', () {
    test('fonte de add-on expõe o addonId', () {
      final playlist = M3uPlaylist(
        id: 'addon:vikings.tv',
        name: 'Vikings',
        url: 'https://x.m3u',
        source: 'addon:vikings.tv',
      );
      expect(playlist.isFromAddon, isTrue);
      expect(playlist.addonId, 'vikings.tv');
    });

    test('roundtrip JSON com erro e contagem', () {
      final playlist = M3uPlaylist(
        id: 'p1',
        name: 'Lista',
        url: 'https://x.m3u',
        channelCount: 120,
        lastError: 'HTTP 404',
        lastUpdated: DateTime(2026, 3, 3),
      );
      final restored = M3uPlaylist.fromJson(playlist.toJson());
      expect(restored.channelCount, 120);
      expect(restored.lastError, 'HTTP 404');
      expect(restored.lastUpdated, playlist.lastUpdated);
    });
  });

  group('Catálogo embutido', () {
    test('contém Vikings e KelTec como presets comunitários', () {
      final names = AddonService.catalog.map((e) => e.name).toList();
      expect(names, contains('Vikings'));
      expect(names, contains('KelTec'));
      final vikings = AddonService.catalog.firstWhere((e) => e.name == 'Vikings');
      expect(vikings.community, isTrue);
      // Vikings tem fonte oficial verificada (addons.xml no formato Kodi);
      // KelTec continua pedindo a URL do usuário (sem endereço fixo).
      expect(vikings.presetUrl,
          'https://raw.githubusercontent.com/vikingskoditeam/vikingskoditeam.github.io/master/matrix/addons.xml');
      final keltec = AddonService.catalog.firstWhere((e) => e.name == 'KelTec');
      expect(keltec.presetUrl, isNull);
    });

    test('presets iptv-org são instaláveis direto (URL pronta)', () {
      final withUrl = AddonService.catalog.where((e) => e.presetUrl != null).toList();
      expect(withUrl.length, greaterThanOrEqualTo(8));
      for (final e in withUrl) {
        expect(e.presetUrl!.startsWith('https://'), isTrue, reason: e.name);
      }
    });

    test('toAddon gera add-on válido de playlist', () {
      final entry = AddonService.catalog.first;
      final addon = entry.toAddon();
      expect(addon.id, entry.id);
      expect(addon.type, AddonType.playlist);
      expect(addon.enabled, isTrue);
    });
  });
}

void _m3uPlaylistExtra() {}

group('M3uPlaylist — favoritos e data de adição', () {
    test('addedAt default e persistência', () {
      final p = M3uPlaylist(id: 'x', name: 'X', url: 'https://a.m3u');
      expect(p.addedAt, isNotNull);
      final restored = M3uPlaylist.fromJson(p.toJson());
      expect(restored.favorite, isFalse);
      final withFav = p.copyWith(favorite: true);
      expect(withFav.favorite, isTrue);
      expect(M3uPlaylist.fromJson(withFav.toJson()).favorite, isTrue);
    });
  });
