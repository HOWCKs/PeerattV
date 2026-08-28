import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/services/watchmode_service.dart';

void main() {
  group('WatchmodeService.dedupeByService', () {
    test('mantém prioridade sub > free > rent > buy por serviço', () {
      final sources = [
        const WatchmodeSource(
            sourceId: '1',
            name: 'Netflix',
            type: 'rent',
            region: 'BRA',
            webUrl: 'https://n.com/1'),
        const WatchmodeSource(
            sourceId: '2',
            name: 'Netflix',
            type: 'sub',
            region: 'BRA',
            webUrl: 'https://n.com/2'),
        const WatchmodeSource(
            sourceId: '3',
            name: 'Netflix',
            type: 'free',
            region: 'BRA',
            webUrl: 'https://n.com/3'),
      ];
      final deduped = WatchmodeService.dedupeByService(sources);
      expect(deduped.length, 1);
      expect(deduped.first.type, 'sub');
    });

    test('serviços diferentes permanecem', () {
      final sources = [
        const WatchmodeSource(
            sourceId: '1',
            name: 'Netflix',
            type: 'sub',
            region: 'BRA',
            webUrl: 'https://n.com'),
        const WatchmodeSource(
            sourceId: '2',
            name: 'Prime Video',
            type: 'sub',
            region: 'BRA',
            webUrl: 'https://p.com'),
      ];
      final deduped = WatchmodeService.dedupeByService(sources);
      expect(deduped.length, 2);
    });

    test('lista vazia retorna vazia', () {
      expect(WatchmodeService.dedupeByService(const []), isEmpty);
    });
  });

  group('WatchmodeTitle', () {
    test('fromJson parseia série', () {
      final t = WatchmodeTitle.fromJson({
        'id': 3173903,
        'name': 'Breaking Bad',
        'type': 'tv_series',
        'year': 2008,
        'imdb_id': 'tt0903747',
      });
      expect(t.isSeries, isTrue);
      expect(t.year, 2008);
      expect(t.imdbId, 'tt0903747');
    });

    test('fromJson parseia filme', () {
      final t = WatchmodeTitle.fromJson({
        'id': 1,
        'name': 'Interstellar',
        'type': 'movie',
      });
      expect(t.isSeries, isFalse);
    });
  });

  group('WatchmodeSource', () {
    test('typeLabel em português', () {
      const sub = WatchmodeSource(
          sourceId: '1', name: 'N', type: 'sub', region: 'BRA', webUrl: 'u');
      const free = WatchmodeSource(
          sourceId: '2', name: 'T', type: 'free', region: 'BRA', webUrl: 'u');
      const rent = WatchmodeSource(
          sourceId: '3', name: 'G', type: 'rent', region: 'BRA', webUrl: 'u');
      expect(sub.typeLabel, 'Assinatura');
      expect(free.typeLabel, 'Grátis');
      expect(rent.typeLabel, 'Alugar');
    });
  });
}
