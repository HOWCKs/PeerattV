import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:peerattv/providers/favorites_provider.dart';

void main() {
  group('FavoritesProvider', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('initial favorites empty', () async {
      final provider = FavoritesProvider();
      // Wait for async load
      await Future.delayed(const Duration(milliseconds: 100));
      expect(provider.favorites, isEmpty);
    });

    test('toggleFavorite adds and removes', () async {
      final provider = FavoritesProvider();
      await Future.delayed(const Duration(milliseconds: 100));

      expect(provider.isFavorite('Test.us'), false);

      await provider.toggleFavorite('Test.us');
      expect(provider.isFavorite('Test.us'), true);
      expect(provider.favorites.length, 1);

      await provider.toggleFavorite('Test.us');
      expect(provider.isFavorite('Test.us'), false);
      expect(provider.favorites.length, 0);
    });

    test('addFavorite and removeFavorite', () async {
      final provider = FavoritesProvider();
      await Future.delayed(const Duration(milliseconds: 100));

      await provider.addFavorite('Channel1');
      await provider.addFavorite('Channel2');

      expect(provider.favorites.length, 2);
      expect(provider.isFavorite('Channel1'), true);

      await provider.removeFavorite('Channel1');
      expect(provider.favorites.length, 1);
      expect(provider.isFavorite('Channel1'), false);
    });

    test('clearFavorites removes all', () async {
      final provider = FavoritesProvider();
      await Future.delayed(const Duration(milliseconds: 100));

      await provider.addFavorite('C1');
      await provider.addFavorite('C2');
      expect(provider.favorites.length, 2);

      await provider.clearFavorites();
      expect(provider.favorites, isEmpty);
    });
  });
}
