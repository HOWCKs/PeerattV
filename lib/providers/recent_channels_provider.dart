import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RecentChannelsProvider extends ChangeNotifier {
  static const String _key = 'recent_watched_channels';
  static const int _maxRecents = 20;

  final List<String> _recentIds = [];
  bool _isLoaded = false;
  Future<void>? _loadingFuture;

  List<String> get recentIds => List.unmodifiable(_recentIds);
  bool get isLoaded => _isLoaded;
  bool get hasRecents => _recentIds.isNotEmpty;

  RecentChannelsProvider() {
    _loadingFuture = _loadRecents();
  }

  Future<void> ensureLoaded() async {
    if (_loadingFuture != null) {
      await _loadingFuture;
    }
  }

  Future<void> _loadRecents() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_key) ?? [];
      _recentIds.clear();
      _recentIds.addAll(list);
      _isLoaded = true;
      notifyListeners();
    } catch (_) {
      _isLoaded = true;
      notifyListeners();
    }
  }

  Future<void> _saveRecents() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, _recentIds);
    } catch (_) {}
  }

  /// Adds a channel to the top of recent list
  Future<void> addRecent(String channelId) async {
    if (channelId.isEmpty) return;
    await ensureLoaded();

    _recentIds.remove(channelId);
    _recentIds.insert(0, channelId);

    if (_recentIds.length > _maxRecents) {
      _recentIds.removeRange(_maxRecents, _recentIds.length);
    }

    notifyListeners();
    await _saveRecents();
  }

  /// Removes a channel from recent list
  Future<void> removeRecent(String channelId) async {
    await ensureLoaded();
    if (_recentIds.remove(channelId)) {
      notifyListeners();
      await _saveRecents();
    }
  }

  /// Clears all recent channels
  Future<void> clearRecents() async {
    await ensureLoaded();
    _recentIds.clear();
    notifyListeners();
    await _saveRecents();
  }

  bool isRecent(String channelId) => _recentIds.contains(channelId);
}
