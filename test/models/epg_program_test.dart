import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/models/epg_program.dart';

void main() {
  group('EpgProgram model', () {
    test('isLive, progress and remainingMinutes calculation', () {
      final now = DateTime.now();
      final program = EpgProgram(
        channelId: 'Globo.br',
        title: 'Jornal Nacional',
        description: 'Principais notícias do dia',
        category: 'Notícias',
        start: now.subtract(const Duration(minutes: 30)),
        end: now.add(const Duration(minutes: 30)),
      );

      expect(program.isLive, isTrue);
      expect(program.isPast, isFalse);
      expect(program.isUpcoming, isFalse);
      expect(program.durationMinutes, 60);
      expect(program.progress, greaterThanOrEqualTo(0.4));
      expect(program.progress, lessThanOrEqualTo(0.6));
      expect(program.remainingMinutes, greaterThan(20));
      expect(program.remainingFormatted.contains('min'), isTrue);
    });

    test('toJson and fromJson serialization', () {
      final start = DateTime(2026, 8, 26, 20, 0);
      final end = DateTime(2026, 8, 26, 21, 30);
      final program = EpgProgram(
        channelId: 'Test.us',
        title: 'Movie Night',
        description: 'Action movie',
        category: 'Filme',
        start: start,
        end: end,
      );

      final json = program.toJson();
      final parsed = EpgProgram.fromJson(json);

      expect(parsed.channelId, 'Test.us');
      expect(parsed.title, 'Movie Night');
      expect(parsed.description, 'Action movie');
      expect(parsed.category, 'Filme');
      expect(parsed.timeRangeFormatted, '20:00 - 21:30');
    });
  });
}
