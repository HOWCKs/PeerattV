import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/models/epg_guide.dart';

void main() {
  group('EpgGuide model', () {
    test('fromJson and toJson', () {
      final json = {
        'channel': 'Globo.br',
        'site': 'meuguia.tv',
        'site_id': 'globo',
        'lang': 'por',
        'url': 'https://example.com/epg.xml',
        'days': 2,
      };

      final guide = EpgGuide.fromJson(json);
      expect(guide.channel, 'Globo.br');
      expect(guide.site, 'meuguia.tv');
      expect(guide.siteId, 'globo');
      expect(guide.lang, 'por');
      expect(guide.url, 'https://example.com/epg.xml');
      expect(guide.days, 2);

      final outJson = guide.toJson();
      expect(outJson['channel'], 'Globo.br');
      expect(outJson['site'], 'meuguia.tv');
    });
  });
}
