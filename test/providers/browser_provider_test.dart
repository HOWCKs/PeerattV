import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/providers/browser_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('BrowserProvider', () {
    test('recordVisit grava, deduplica e limita histórico', () async {
      final p = BrowserProvider();
      await p.load();

      await p.recordVisit('https://youtube.com', 'YouTube', private: false);
      await p.recordVisit('https://netflix.com', 'Netflix', private: false);
      await p.recordVisit('https://youtube.com', 'YouTube', private: false);

      expect(p.history.length, 2);
      expect(p.history.first.url, 'https://youtube.com'); // mais recente primeiro
    });

    test('modo privado NÃO grava histórico', () async {
      final p = BrowserProvider();
      await p.load();
      await p.recordVisit('https://secreto.com', 'Secreto', private: true);
      expect(p.history, isEmpty);
    });

    test('favoritos: adicionar, deduplicar, checar e remover', () async {
      final p = BrowserProvider();
      await p.load();

      await p.addFavorite('https://globoplay.globo.com', 'Globoplay');
      await p.addFavorite('https://globoplay.globo.com', 'Globoplay');
      expect(p.favorites.length, 1);
      expect(p.isFavorite('https://globoplay.globo.com'), isTrue);

      await p.removeFavorite('https://globoplay.globo.com');
      expect(p.isFavorite('https://globoplay.globo.com'), isFalse);
    });

    test('removeHistoryEntry e clearHistory', () async {
      final p = BrowserProvider();
      await p.load();
      await p.recordVisit('https://a.com', 'A', private: false);
      await p.recordVisit('https://b.com', 'B', private: false);

      await p.removeHistoryEntry('https://a.com');
      expect(p.history.length, 1);
      expect(p.history.first.url, 'https://b.com');

      await p.clearHistory();
      expect(p.history, isEmpty);
    });

    test('recentHosts deduplica por host', () async {
      final p = BrowserProvider();
      await p.load();
      await p.recordVisit('https://www.youtube.com/watch?v=1', 'YT 1', private: false);
      await p.recordVisit('https://www.youtube.com/watch?v=2', 'YT 2', private: false);
      await p.recordVisit('https://netflix.com', 'Netflix', private: false);

      final hosts = p.recentHosts.map((v) => v.host).toList();
      expect(hosts, ['netflix.com', 'youtube.com']); // recentes primeiro, 1 por host
    });

    test('engine persiste e gera URL de busca', () async {
      final p = BrowserProvider();
      await p.load();
      expect(p.engine, SearchEngine.google);

      await p.setEngine(SearchEngine.duckduckgo);
      expect(p.engine.label, 'DuckDuckGo');

      final p2 = BrowserProvider();
      await p2.load();
      expect(p2.engine, SearchEngine.duckduckgo);
      expect(p2.engine.searchUrl('globo'), contains('duckduckgo.com'));
    });
  });

  group('BrowserProvider.resolveInput', () {
    test('URL com domínio vira https direto', () {
      expect(
        BrowserProvider.resolveInput('netflix.com', SearchEngine.google),
        'https://netflix.com',
      );
      expect(
        BrowserProvider.resolveInput('https://a.com/x?q=1', SearchEngine.google),
        'https://a.com/x?q=1',
      );
    });

    test('texto com espaço ou sem ponto vira busca', () {
      expect(
        BrowserProvider.resolveInput('caze tv ao vivo', SearchEngine.bing),
        contains('bing.com'),
      );
      expect(
        BrowserProvider.resolveInput('cazetv', SearchEngine.google),
        contains('google.com/search'),
      );
    });

    test('entrada vazia retorna vazio', () {
      expect(BrowserProvider.resolveInput('  ', SearchEngine.google), '');
    });
  });
}
