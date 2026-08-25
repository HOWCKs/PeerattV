import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/models/logo.dart';

void main() {
  group('ChannelLogo model', () {
    test('fromJson parses correctly', () {
      final json = {
        'channel': 'TestChannel.us',
        'url': 'https://example.com/logo.png',
        'in_use': true,
        'width': 200,
        'height': 200,
        'format': 'PNG',
      };

      final logo = ChannelLogo.fromJson(json);

      expect(logo.channel, 'TestChannel.us');
      expect(logo.url, 'https://example.com/logo.png');
      expect(logo.inUse, true);
      expect(logo.width, 200);
      expect(logo.height, 200);
      expect(logo.format, 'PNG');
    });

    test('handles missing optional fields', () {
      final json = {
        'channel': 'Minimal.id',
        'url': 'https://example.com/logo.png',
      };

      final logo = ChannelLogo.fromJson(json);

      expect(logo.channel, 'Minimal.id');
      expect(logo.url, 'https://example.com/logo.png');
      expect(logo.inUse, true); // default true
      expect(logo.tags, isEmpty);
    });
  });
}
