import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/providers/recent_channels_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('RecentChannelsProvider', () {
    late RecentChannelsProvider provider;

    setUp(() async {
      SharedPreferences.setMockInitialValues({
        'recent_watched_channels': ['Globo.br', 'SBT.br'],
      });
      provider = RecentChannelsProvider();
      await provider.ensureLoaded();
    });

    test('loads initial recents from SharedPreferences', () {
      expect(provider.recentIds.contains('Globo.br'), isTrue);
      expect(provider.isRecent('Globo.br'), isTrue);
    });

    test('addRecent moves item to top and removes duplicate', () async {
      await provider.addRecent('Band.br');
      expect(provider.recentIds.first, 'Band.br');

      await provider.addRecent('Globo.br');
      expect(provider.recentIds.first, 'Globo.br');
      expect(provider.recentIds.where((id) => id == 'Globo.br').length, 1);
    });

    test('clearRecents empties the list', () async {
      await provider.clearRecents();
      expect(provider.recentIds, isEmpty);
      expect(provider.hasRecents, isFalse);
    });

    test('removeRecent removes target item', () async {
      await provider.removeRecent('Globo.br');
      expect(provider.isRecent('Globo.br'), isFalse);
      expect(provider.recentIds.contains('Globo.br'), isFalse);
    });
  });
}
