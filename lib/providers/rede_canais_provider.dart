import 'package:flutter/foundation.dart';

import '../models/rede_canais_channel.dart';
import '../services/rede_canais_service.dart';

enum RedeCanaisLoadState { initial, loading, loaded, error, empty }

class RedeCanaisProvider extends ChangeNotifier {
  static const String uncategorizedCategory = 'Não informado';

  final RedeCanaisService _service;

  RedeCanaisProvider({RedeCanaisService? service})
      : _service = service ?? RedeCanaisService();

  List<RedeCanaisChannel> _channels = [];
  RedeCanaisLoadState _state = RedeCanaisLoadState.initial;
  String? _errorMessage;
  String _searchQuery = '';
  String? _selectedCategory;
  DateTime? _lastUpdated;

  List<RedeCanaisChannel> get channels => List.unmodifiable(_channels);
  RedeCanaisLoadState get state => _state;
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  String? get selectedCategory => _selectedCategory;
  DateTime? get lastUpdated => _lastUpdated;

  List<String> get availableCategories {
    final categories = <String>{};
    for (final channel in _channels) {
      if (channel.hasKnownCategory) categories.add(channel.category!);
    }
    if (_channels.any((channel) => !channel.hasKnownCategory)) {
      categories.add(uncategorizedCategory);
    }

    final result = categories.toList();
    result.sort((a, b) {
      if (a == b) return 0;
      if (a == uncategorizedCategory) return 1;
      if (b == uncategorizedCategory) return -1;
      return a.compareTo(b);
    });
    return result;
  }

  List<RedeCanaisChannel> get filteredChannels {
    var result = _channels;
    final query = _searchQuery.trim().toLowerCase();
    if (query.isNotEmpty) {
      result = result
          .where((channel) => channel.searchableText.contains(query))
          .toList();
    }

    final selected = _selectedCategory;
    if (selected != null) {
      if (selected == uncategorizedCategory) {
        result = result.where((channel) => !channel.hasKnownCategory).toList();
      } else {
        result = result.where((channel) {
          return channel.hasKnownCategory &&
              channel.category!.toLowerCase() == selected.toLowerCase();
        }).toList();
      }
    }

    return List.unmodifiable(result);
  }

  Future<void> loadChannels() async {
    _state = RedeCanaisLoadState.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final channels = await _service.fetchChannels();
      _channels = channels;
      _lastUpdated = DateTime.now();
      _state = channels.isEmpty ? RedeCanaisLoadState.empty : RedeCanaisLoadState.loaded;
    } catch (error) {
      _errorMessage = error.toString();
      _state = _channels.isEmpty ? RedeCanaisLoadState.error : RedeCanaisLoadState.loaded;
    }
    notifyListeners();
  }

  Future<void> retry() => loadChannels();

  void setSearchQuery(String query) {
    _searchQuery = query;
    _updateFilterState();
    notifyListeners();
  }

  void setCategory(String? category) {
    _selectedCategory = category;
    _updateFilterState();
    notifyListeners();
  }

  void clearSearch() {
    setSearchQuery('');
  }

  void clearFilters() {
    _searchQuery = '';
    _selectedCategory = null;
    _updateFilterState();
    notifyListeners();
  }

  void _updateFilterState() {
    if (_channels.isEmpty) return;
    _state = filteredChannels.isEmpty
        ? RedeCanaisLoadState.empty
        : RedeCanaisLoadState.loaded;
  }
}
