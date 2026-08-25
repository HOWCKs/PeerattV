import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FavoritesProvider extends ChangeNotifier {
  static const String _key = 'favorite_channels';
  final Set<String> _favorites = {};
  bool _isLoaded = false;

  Set<String> get favorites => Set.unmodifiable(_favorites);
  bool get isLoaded => _isLoaded;

  FavoritesProvider() {
    _loadFavorites();
  }

  Future<void> _loadFavorites() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_key) ?? [];
      _favorites.addAll(list);
      _isLoaded = true;
      notifyListeners();
    } catch (_) {
      _isLoaded = true;
      notifyListeners();
    }
  }

  Future<void> _saveFavorites() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, _favorites.toList());
    } catch (_) {}
  }

  bool isFavorite(String channelId) => _favorites.contains(channelId);

  Future<void> toggleFavorite(String channelId) async {
    if (_favorites.contains(channelId)) {
      _favorites.remove(channelId);
    } else {
      _favorites.add(channelId);
    }
    notifyListeners();
    await _saveFavorites();
  }

  Future<void> addFavorite(String channelId) async {
    if (_favorites.add(channelId)) {
      notifyListeners();
      await _saveFavorites();
    }
  }

  Future<void> removeFavorite(String channelId) async {
    if (_favorites.remove(channelId)) {
      notifyListeners();
      await _saveFavorites();
    }
  }

  Future<void> clearFavorites() async {
    _favorites.clear();
    notifyListeners();
    await _saveFavorites();
  }
}
