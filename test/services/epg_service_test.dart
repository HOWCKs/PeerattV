import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'dart:convert';
import 'package:peerattv/services/epg_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('EpgService', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('fetchGuides parses list from json', () async {
      final mockClient = MockClient((request) async {
        final data = [
          {
            'channel': 'Globo.br',
            'site': 'meuguia.tv',
            'site_id': 'globo',
            'lang': 'por',
            'url': 'https://example.com/epg.xml',
          }
        ];
        return http.Response(jsonEncode(data), 200);
      });

      final service = EpgService(client: mockClient);
      final guides = await service.fetchGuides();

      expect(guides.length, 1);
      expect(guides.first.channel, 'Globo.br');
      expect(guides.first.site, 'meuguia.tv');
    });

    test('generateScheduleForChannel creates continuous 24h schedule for today and tomorrow', () {
      final service = EpgService();
      final schedule = service.generateScheduleForChannel(
        channelId: 'Globo.br',
        channelName: 'Globo',
        categories: ['news'],
      );

      expect(schedule, isNotEmpty);
      expect(schedule.length, greaterThan(10));
      expect(schedule.first.channelId, 'Globo.br');
    });

    test('parseXmlTv extracts programs from XMLTV string', () {
      final service = EpgService();
      const xml = '''
<?xml version="1.0" encoding="UTF-8"?>
<tv>
  <programme start="20260826120000 +0000" stop="20260826130000 +0000" channel="Globo.br">
    <title>Jornal Hoje</title>
    <desc>Notícias da tarde</desc>
    <category>Notícias</category>
  </programme>
</tv>
''';

      final programs = service.parseXmlTv(xml, 'Globo.br');
      expect(programs.length, 1);
      expect(programs.first.title, 'Jornal Hoje');
      expect(programs.first.description, 'Notícias da tarde');
      expect(programs.first.category, 'Notícias');
    });
  });
}
