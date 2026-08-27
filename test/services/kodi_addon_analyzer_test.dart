import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/models/addon.dart';
import 'package:peerattv/services/kodi_addon_analyzer.dart';
import 'package:peerattv/services/kodi_repo_service.dart';

Addon _addon({String? version, String? datadir}) => Addon(
      id: 'plugin.video.demo',
      name: 'Demo',
      type: AddonType.kodi,
      url: 'https://x.com/addons.xml',
      version: version ?? '2.1.4',
      repoId: 'r',
      repoName: 'R',
      repoDataDir: datadir ?? 'https://exemplo.com/repo/Plugins/',
    );

Uint8List _zip(Map<String, String> files) {
  final archive = Archive();
  files.forEach((name, content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  });
  final encoded = ZipEncoder().encode(archive);
  return Uint8List.fromList(encoded!);
}

void main() {
  group('KodiRepoService.zipUrlFor', () {
    test('monta a URL do zip no layout de mirror Kodi', () {
      expect(
        KodiRepoService.zipUrlFor(_addon()),
        'https://exemplo.com/repo/Plugins/plugin.video.demo/plugin.video.demo-2.1.4.zip',
      );
    });

    test('retorna null sem datadir ou versão', () {
      final noDatadir = Addon(
        id: 'plugin.video.demo',
        name: 'Demo',
        type: AddonType.kodi,
        url: 'https://x.com/addons.xml',
        version: '2.1.4',
        repoId: 'r',
        repoName: 'R',
        repoDataDir: null,
      );
      expect(KodiRepoService.zipUrlFor(noDatadir), isNull);
      final noVersion = Addon(
        id: 'plugin.video.demo',
        name: 'Demo',
        type: AddonType.kodi,
        url: 'https://x.com/addons.xml',
        version: null,
        repoId: 'r',
        repoName: 'R',
        repoDataDir: 'https://exemplo.com/repo/Plugins/',
      );
      expect(KodiRepoService.zipUrlFor(noVersion), isNull);
    });
  });

  group('KodiAddonAnalyzer', () {
    test('encontra lista M3U em texto plano dentro do zip', () {
      final zip = _zip({
        'plugin.video.demo/addon.xml': '<addon id="plugin.video.demo"/>',
        'plugin.video.demo/default.py':
            "url = 'https://servidor.exemplo.com/lista/tv.m3u8'\n",
      });
      final report = KodiAddonAnalyzer().analyzeBytes(zip, _addon());

      expect(report.ok, isTrue);
      expect(report.m3uUrls.length, 1);
      expect(report.m3uUrls.first.toString(),
          'https://servidor.exemplo.com/lista/tv.m3u8');
      expect(report.hasPlaylists, isTrue);
      expect(report.filesScanned, 2); // addon.xml + default.py
    });

    test('desofusca camada zlib+base64(reverse) e acha endpoint Xtream', () {
      final hidden =
          'PLAYER_API https://painel.exemplo.net:80/get.php?username=u&password=p&type=m3u_plus&output=ts';
      final compressed = ZLibCodec().encode(utf8.encode(hidden));
      var payload = base64.encode(compressed);
      payload = String.fromCharCodes(payload.codeUnits.reversed);
      final py = "#encoded by Kodi\nexec((_)(b'$payload'))\n";

      final zip = _zip({
        'plugin.video.demo/default.py': py,
      });
      final report = KodiAddonAnalyzer().analyzeBytes(zip, _addon());

      expect(report.ok, isTrue);
      expect(report.layersDecoded, greaterThanOrEqualTo(1));
      expect(report.xtreamUrls.length, 1);
      expect(report.xtreamUrls.first.host, 'painel.exemplo.net');
      expect(report.hasPlaylists, isTrue);
    });

    test('scraper puro (sem listas) gera relatório honesto com fontes', () {
      final zip = _zip({
        'plugin.video.demo/default.py':
            "import xbmc\nsite = 'https://scraper.exemplo.top/filmes/'\n",
      });
      final report = KodiAddonAnalyzer().analyzeBytes(zip, _addon());

      expect(report.ok, isTrue);
      expect(report.hasPlaylists, isFalse);
      expect(report.sourceSites, contains('scraper.exemplo.top'));
    });

    test('zip corrompido retorna erro amigável', () {
      final report =
          KodiAddonAnalyzer().analyzeBytes(Uint8List.fromList([1, 2, 3]), _addon());
      expect(report.ok, isFalse);
      expect(report.error, isNotNull);
    });

    test('análise do fixture real do parser: bases de zip priorizadas', () {
      final fixture =
          File('test/fixtures/kodi_addons_sample.xml').readAsStringSync();
      final parsed =
          KodiRepoService.parseAddonsXml(fixture, xmlUrl: 'https://exemplo.com/fonte/matrix/addons.xml');
      final plugin =
          parsed.addons.firstWhere((a) => a.id == 'plugin.video.demo');
      // Sem datadir auto-referente: base 1 = diretório do próprio
      // addons.xml (correto para Vikings), base 2 = datadir do repository.*
      // (repo pai), tentadas na ordem no download.
      expect(plugin.repoDataDir, 'https://exemplo.com/fonte/matrix/');
      expect(plugin.zipBases.first, 'https://exemplo.com/fonte/matrix/');
      expect(plugin.zipBases, contains('https://exemplo.com/repo/matrix/'));
      expect(
        KodiRepoService.zipUrlFor(plugin),
        'https://exemplo.com/fonte/matrix/plugin.video.demo/plugin.video.demo-4.0.0+nexus.1.zip',
      );
    });

    test('zipUrlCandidatesFor gera subpasta e plano nas bases em ordem', () {
      final addon = _addon();
      final urls = KodiRepoService.zipUrlCandidatesFor(addon);
      expect(urls.first,
          'https://exemplo.com/repo/Plugins/plugin.video.demo/plugin.video.demo-2.1.4.zip');
      expect(urls, contains(
          'https://exemplo.com/repo/Plugins/plugin.video.demo/plugin.video.demo-2.1.4.zip'));
      expect(urls, contains('https://exemplo.com/repo/Plugins/plugin.video.demo-2.1.4.zip'));
      // variante sem '+'
      expect(urls, contains(
          'https://exemplo.com/repo/Plugins/plugin.video.demo/plugin.video.demo-2.1.4.zip'));
    });
  });
}
