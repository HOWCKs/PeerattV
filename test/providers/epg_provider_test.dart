import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/providers/epg_provider.dart';
import 'package:peerattv/services/epg_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('EpgProvider', () {
    late EpgProvider provider;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      provider = EpgProvider(service: EpgService());
    });

    tearDown(() {
      provider.dispose();
    });

    test('loadEpgForChannel populates schedule and allows live/next lookups', () async {
      final schedule = await provider.loadEpgForChannel(
        'Globo.br',
        channelName: 'Globo',
        categories: ['news'],
      );

      expect(schedule, isNotEmpty);
      expect(provider.getSchedule('Globo.br'), isNotEmpty);

      final live = provider.getLiveProgram('Globo.br');
      expect(live, isNotNull);

      final upcoming = provider.getUpcomingPrograms('Globo.br');
      expect(upcoming, isNotNull);
    });
  });
}
