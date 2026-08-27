import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/models/addon.dart';
import 'package:peerattv/services/kodi_addon_analyzer.dart';
import 'package:peerattv/services/kodi_settings_service.dart';

const _settingsV1 = '''
<settings>
  <category label="[COLOR blue]LOGIN[/COLOR]">
    <setting label="[B]Servidor[/B]" type="lsep"/>
    <setting id="host" type="text" default="painel.exemplo.com" label="Servidor / DNS"/>
    <setting id="porta" type="number" default="80" label="Porta"/>
    <setting id="username" type="text" default="" label="Usuário"/>
    <setting id="password" type="text" option="hidden" default="" label="Senha"/>
    <setting id="hd" type="bool" default="true" label="Somente HD"/>
    <setting id="qualidade" type="enum" values="SD|HD|FHD" default="1" label="Qualidade padrão"/>
    <setting id="player" type="labelenum" values="KODI|MX" default="MX" label="Player"/>
    <setting id="escondido" type="text" visible="false" default="x" label="Hidden"/>
    <setting id="ajuda" type="action" action="RunScript(x, ajuda)" label="Ajuda"/>
  </category>
</settings>
''';

const _settingsV2 = '''
<settings version="2">
  <setting id="host" type="text">
    <label>Servidor</label>
    <default>srv.exemplo.org</default>
  </setting>
  <setting id="token" type="text" secret="true">
    <label>Token</label>
  </setting>
</settings>
''';

Addon _addon() => Addon(
      id: 'plugin.video.demo',
      name: 'Demo',
      type: AddonType.kodi,
      url: 'https://x.com/addons.xml',
      version: '1.0.0',
      repoId: 'r',
      repoName: 'R',
      repoDataDir: 'https://exemplo.com/repo/Plugins/',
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
  group('parseKodiSettingsXml (v1)', () {
    late KodiSettingsTemplate template;

    setUp(() => template = parseKodiSettingsXml(_settingsV1));

    test('remove BBCode dos rótulos', () {
      final host = template.field('host')!;
      expect(host.label, 'Servidor / DNS');
    });

    test('rótulo numérico (id de localização) vira o id formatado', () {
      // labels de categoria aqui eram BBCode/strings; testamos via campo sem label:
      final t = parseKodiSettingsXml(
          '<settings><setting id="meu_campo" type="text" label="30010"/></settings>');
      expect(t.fields.first.label, 'Meu campo');
    });

    test('campos não editáveis marcados (lsep/action)', () {
      final lsep = template.fields.firstWhere((f) => f.type == 'lsep');
      expect(lsep.isEditable, isFalse);
      final action = template.fields.firstWhere((f) => f.type == 'action');
      expect(action.isEditable, isFalse);
    });

    test('hidden detecta senha', () {
      expect(template.field('password')!.hidden, isTrue);
      expect(template.field('username')!.hidden, isFalse);
    });

    test('enum: default por índice convertido para o valor', () {
      final q = template.field('qualidade')!;
      expect(q.values, ['SD', 'HD', 'FHD']);
      expect(q.defaultValue, 'HD'); // índice 1
      expect(q.isChoice, isTrue);
    });

    test('labelenum: default é o próprio valor', () {
      final p = template.field('player')!;
      expect(p.defaultValue, 'MX');
    });

    test('visible=false é ignorado e hasEditable true', () {
      expect(template.field('escondido'), isNull);
      expect(template.hasEditable, isTrue);
    });

    test('bool com default true', () {
      expect(template.field('hd')!.defaultValue, 'true');
    });
  });

  group('parseKodiSettingsXml (v2)', () {
    test('parse essencial: label/default/secret', () {
      final t = parseKodiSettingsXml(_settingsV2);
      expect(t.field('host')!.defaultValue, 'srv.exemplo.org');
      expect(t.field('token')!.hidden, isTrue);
    });
  });

  group('findXtreamCandidates', () {
    test('monta URLs M3U/EPG/player_api com host, porta, usuário e senha', () {
      final values = {
        'host': 'painel.exemplo.com',
        'porta': '8080',
        'username': 'joao',
        'password': 'secreta',
      };
      final detection = findXtreamCandidates(values, parseKodiSettingsXml(_settingsV1).fields);

      expect(detection.candidates.length, 1);
      final c = detection.candidates.first;
      expect(c.base, 'http://painel.exemplo.com:8080');
      expect(
        c.m3uUrl(),
        'http://painel.exemplo.com:8080/get.php?username=joao&password=secreta&type=m3u_plus&output=ts',
      );
      expect(
        c.epgUrl(),
        'http://painel.exemplo.com:8080/xmltv.php?username=joao&password=secreta',
      );
      expect(c.playerApiUrl(), contains('player_api.php'));
    });

    test('URL completa com https define o esquema', () {
      final values = {
        'host': 'https://painel.exemplo.com',
        'username': 'joao',
        'password': 'secreta',
      };
      final detection = findXtreamCandidates(values, parseKodiSettingsXml(_settingsV1).fields);
      expect(detection.candidates.first.scheme, 'https');
      expect(detection.candidates.first.m3uUrl(), startsWith('https://'));
    });

    test('get.php pronto vai para directUrls', () {
      final fields = parseKodiSettingsXml(
              '<settings><setting id="url_lista" type="text" label="URL da lista"/></settings>')
          .fields;
      final values = {
        'url_lista':
            'http://servidor.com/get.php?username=a&password=b&type=m3u_plus',
      };
      final detection = findXtreamCandidates(values, fields);
      expect(detection.directUrls.length, 1);
      expect(detection.candidates, isEmpty);
    });

    test('sem senha não gera candidato', () {
      final values = {'host': 'painel.com', 'username': 'joao'};
      final detection = findXtreamCandidates(values, parseKodiSettingsXml(_settingsV1).fields);
      expect(detection.isEmpty, isTrue);
    });
  });

  group('KodiAddonAnalyzer + settings', () {
    test('report.settings extraído do zip do add-on', () {
      final zip = _zip({
        'plugin.video.demo/addon.xml': '<addon id="plugin.video.demo"/>',
        'plugin.video.demo/resources/settings.xml': _settingsV1,
        'plugin.video.demo/default.py': "print('oi')\n",
      });
      final report = KodiAddonAnalyzer().analyzeBytes(zip, _addon());

      expect(report.settings, isNotNull);
      expect(report.settings!.hasEditable, isTrue);
      expect(report.settings!.field('username'), isNotNull);
    });

    test('zip sem settings.xml → report.settings null', () {
      final zip = _zip({
        'plugin.video.demo/addon.xml': '<addon id="plugin.video.demo"/>',
      });
      final report = KodiAddonAnalyzer().analyzeBytes(zip, _addon());
      expect(report.settings, isNull);
    });
  });
}
