/// Estado do navegador integrado: histórico, favoritos e motor de busca.
///
/// Modo privado NÃO grava histórico nem favoritos; ao sair do navegador em
/// modo privado os cookies de sessão são apagados (contas não permanecem).
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum SearchEngine {
  google('Google', 'https://www.google.com/search?q='),
  bing('Bing', 'https://www.bing.com/search?q='),
  duckduckgo('DuckDuckGo', 'https://duckduckgo.com/?q='),
  startpage('Startpage', 'https://www.startpage.com/sp/search?query=');

  final String label;
  final String queryUrl;

  const SearchEngine(this.label, this.queryUrl);

  String searchUrl(String query) =>
      '$queryUrl${Uri.encodeComponent(query)}';
}

class BrowserVisit {
  final String url;
  final String title;
  final DateTime at;

  const BrowserVisit({required this.url, required this.title, required this.at});

  Map<String, dynamic> toJson() => {
        'url': url,
        'title': title,
        'at': at.toIso8601String(),
      };

  factory BrowserVisit.fromJson(Map<String, dynamic> json) => BrowserVisit(
        url: json['url'] as String? ?? '',
        title: json['title'] as String? ?? '',
        at: DateTime.tryParse(json['at'] as String? ?? '') ?? DateTime.now(),
      );

  String get host {
    try {
      return Uri.parse(url).host.replaceFirst('www.', '');
    } catch (_) {
      return url;
    }
  }
}

class BrowserProvider extends ChangeNotifier {
  static const String _historyKey = 'browser_history_json';
  static const String _favsKey = 'browser_favs_json';
  static const String _engineKey = 'browser_engine';
  static const int _historyCap = 300;

  List<BrowserVisit> _history = [];
  List<BrowserVisit> _favorites = [];
  SearchEngine _engine = SearchEngine.google;
  bool _loaded = false;

  List<BrowserVisit> get history => List.unmodifiable(_history);
  List<BrowserVisit> get favorites => List.unmodifiable(_favorites);
  SearchEngine get engine => _engine;
  bool get loaded => _loaded;

  Future<void> load() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final h = prefs.getString(_historyKey);
      if (h != null) {
        _history = (jsonDecode(h) as List)
            .whereType<Map<String, dynamic>>()
            .map(BrowserVisit.fromJson)
            .toList();
      }
      final f = prefs.getString(_favsKey);
      if (f != null) {
        _favorites = (jsonDecode(f) as List)
            .whereType<Map<String, dynamic>>()
            .map(BrowserVisit.fromJson)
            .toList();
      }
      _engine = SearchEngine
          .values[prefs.getInt(_engineKey) ?? 0];
    } catch (_) {}
    _loaded = true;
    notifyListeners();
  }

  Future<void> setEngine(SearchEngine engine) async {
    _engine = engine;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_engineKey, engine.index);
    } catch (_) {}
    notifyListeners();
  }

  /// Registra visita (ignorado em modo privado).
  Future<void> recordVisit(String url, String title, {required bool private}) async {
    if (private || url.isEmpty || url.startsWith('data:')) return;
    _history.removeWhere((v) => v.url == url);
    _history.insert(0, BrowserVisit(url: url, title: title, at: DateTime.now()));
    if (_history.length > _historyCap) {
      _history = _history.sublist(0, _historyCap);
    }
    await _persistHistory();
    notifyListeners();
  }

  Future<void> addFavorite(String url, String title) async {
    _favorites.removeWhere((f) => f.url == url);
    _favorites.insert(0, BrowserVisit(url: url, title: title, at: DateTime.now()));
    await _persistFavorites();
    notifyListeners();
  }

  Future<void> removeFavorite(String url) async {
    _favorites.removeWhere((f) => f.url == url);
    await _persistFavorites();
    notifyListeners();
  }

  bool isFavorite(String url) => _favorites.any((f) => f.url == url);

  Future<void> removeHistoryEntry(String url) async {
    _history.removeWhere((v) => v.url == url);
    await _persistHistory();
    notifyListeners();
  }

  Future<void> clearHistory() async {
    _history.clear();
    await _persistHistory();
    notifyListeners();
  }

  /// Atalhos "recentes" para a home: hosts mais visitados (dedup).
  List<BrowserVisit> get recentHosts {
    final seen = <String>{};
    final out = <BrowserVisit>[];
    for (final v in _history) {
      if (seen.add(v.host)) {
        out.add(v);
        if (out.length >= 8) break;
      }
    }
    return out;
  }

  Future<void> _persistHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_historyKey,
          jsonEncode(_history.map((v) => v.toJson()).toList()));
    } catch (_) {}
  }

  Future<void> _persistFavorites() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_favsKey,
          jsonEncode(_favorites.map((v) => v.toJson()).toList()));
    } catch (_) {}
  }

  /// Normaliza entrada do usuário em URL utilizável.
  static String resolveInput(String input, SearchEngine engine) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return '';
    final looksLikeUrl = trimmed.contains(' ') == false &&
        (trimmed.startsWith('http://') ||
            trimmed.startsWith('https://') ||
            trimmed.contains('.') &&
                !trimmed.contains(' ') &&
                RegExp(r'^[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}').hasMatch(trimmed));
    if (looksLikeUrl) {
      return trimmed.startsWith('http') ? trimmed : 'https://$trimmed';
    }
    return engine.searchUrl(trimmed);
  }
}
