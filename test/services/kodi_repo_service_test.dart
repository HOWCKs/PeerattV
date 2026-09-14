import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/models/addon.dart';
import 'package:peerattv/services/kodi_repo_service.dart';

void main() {
  final fixture = File('test/fixtures/kodi_addons_sample.xml').readAsStringSync();
  const xmlUrl = 'https://exemplo.com/fonte/matrix/addons.xml';

  group('KodiRepoService.parseAddonsXml', () {
    late KodiRepoParseResult result;

    setUp(() {
      result = KodiRepoService.parseAddonsXml(fixture, xmlUrl: xmlUrl);
    });

    test('parseia todos os add-ons', () {
      expect(result.addons.length, 3);
    });

    test('remove BBCode do nome', () {
      final repo = result.addons.firstWhere((a) => a.id == 'repository.vikings');
      expect(repo.name, 'Vikings Repo');
      final plugin = result.addons.firstWhere((a) => a.id == 'plugin.video.demo');
      expect(plugin.name, 'Demo TV');
    });

    test('classifica tipos (repository / plugin / script)', () {
      expect(
          result.addons.firstWhere((a) => a.id == 'repository.vikings').type,
          AddonType.repository);
      expect(result.addons.firstWhere((a) => a.id == 'plugin.video.demo').type,
          AddonType.kodi);
      expect(result.addons.firstWhere((a) => a.id == 'script.demo.tools').type,
          AddonType.kodi);
      final plugin = result.addons.firstWhere((a) => a.id == 'plugin.video.demo');
      expect(plugin.provides, 'video');
    });

    test('repositório: escolhe o <dir> com maior minversion', () {
      final repo = result.addons.firstWhere((a) => a.id == 'repository.vikings');
      expect(repo.repoInfoUrl, 'https://exemplo.com/repo/matrix/addons.xml');
      expect(repo.repoChecksumUrl, 'https://exemplo.com/repo/matrix/addons.xml.md5');
      expect(repo.repoDataDir, 'https://exemplo.com/repo/matrix/');
    });

    test('idioma: prefere pt_br no description', () {
      final plugin = result.addons.firstWhere((a) => a.id == 'plugin.video.demo');
      expect(plugin.description, 'Descrição em português do plugin demo.');
    });

    test('dependências capturadas', () {
      final plugin = result.addons.firstWhere((a) => a.id == 'plugin.video.demo');
      expect(plugin.dependencies,
          containsAll(['xbmc.python 3.0.0', 'script.module.requests']));
    });

    test('ícone relativo resolve contra o datadir do repositório ou dir do xml', () {
      // plugin não tem datadir próprio → usa o diretório do addons.xml
      final plugin = result.addons.firstWhere((a) => a.id == 'plugin.video.demo');
      expect(plugin.iconUrl, 'https://exemplo.com/fonte/matrix/plugin.video.demo/icon.png');
    });

    test('metadados: versão, autor e source', () {
      final plugin = result.addons.firstWhere((a) => a.id == 'plugin.video.demo');
      expect(plugin.version, '4.0.0+nexus.1');
      expect(plugin.author, 'Equipe Demo');
      expect(plugin.sourceUrl, 'https://github.com/exemplo/demo');
    });

    test('nome do repositório vem do primeiro addon repository.*', () {
      expect(result.repoName, 'Vikings Repo');
      expect(result.repoAuthor, 'Vikings Team');
      expect(result.repoVersion, '1.5');
    });
  });

  group('KodiRepoService.sourceCandidates', () {
    test('fonte raiz (GitHub Pages estilo Vikings) gera paths padrão', () {
      final c = KodiRepoService.sourceCandidates('https://vikingskoditeam.github.io');
      expect(c.first, 'https://vikingskoditeam.github.io/addons.xml');
      expect(c.contains('https://vikingskoditeam.github.io/matrix/addons.xml'), isTrue);
      expect(c.contains('https://vikingskoditeam.github.io/leia/addons.xml'), isTrue);
    });

    test('URL direta de addons.xml não gera candidatos extras', () {
      final c = KodiRepoService.sourceCandidates(
          'https://exemplo.com/addons.xml');
      expect(c, ['https://exemplo.com/addons.xml']);
    });

    test('página do repositório GitHub insere candidatos raw/HEAD', () {
      final c = KodiRepoService.sourceCandidates('https://github.com/u/repo');
      expect(c.first, 'https://raw.githubusercontent.com/u/repo/HEAD/addons.xml');
      expect(
          c.any((e) => e == 'https://raw.githubusercontent.com/u/repo/HEAD/matrix/addons.xml'),
          isTrue);
    });

    test('converte github blob para raw antes de montar candidatos', () {
      final c = KodiRepoService.sourceCandidates(
          'https://github.com/u/r/blob/main/repo/addons.xml');
      expect(c, ['https://raw.githubusercontent.com/u/r/main/repo/addons.xml']);
    });
  });

  group('KodiRepoService utilitários', () {
    test('stripBbCode remove tags de formatação', () {
      expect(KodiRepoService.stripBbCode('[B][COLOR white]Vikings[/COLOR][/B]'),
          'Vikings');
      expect(KodiRepoService.stripBbCode('[COLOR blue]Repo[/COLOR] [CR] x'),
          'Repo  x');
    });

    test('classify por prefixo de id', () {
      expect(
          KodiRepoService.classify(id: 'repository.x', hasRepositoryExtension: false),
          AddonType.repository);
      expect(
          KodiRepoService.classify(id: 'plugin.video.x', hasRepositoryExtension: false),
          AddonType.kodi);
      expect(
          KodiRepoService.classify(id: 'script.x', hasRepositoryExtension: false),
          AddonType.kodi);
    });
  });
}
