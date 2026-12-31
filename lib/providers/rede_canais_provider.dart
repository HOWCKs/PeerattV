import 'package:flutter/foundation.dart';

import '../models/rede_canais_channel.dart';
import '../services/rede_canais_service.dart';

enum RedeCanaisLoadState { initial, loading, loaded, error, empty }

class RedeCanaisProvider extends ChangeNotifier {
  final RedeCanaisService _service;

  RedeCanaisProvider({RedeCanaisService? service})
      : _service = service ?? RedeCanaisService();

  List<RedeCanaisChannel> _channels = [];
  RedeCanaisLoadState _state = RedeCanaisLoadState.initial;
  String? _errorMessage;
  String _searchQuery = '';
  DateTime? _lastUpdated;

  List<RedeCanaisChannel> get channels => List.unmodifiable(_channels);
  RedeCanaisLoadState get state => _state;
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  DateTime? get lastUpdated => _lastUpdated;

  List<RedeCanaisChannel> get filteredChannels {
    if (_searchQuery.trim().isEmpty) return List.unmodifiable(_channels);
    final query = _searchQuery.trim().toLowerCase();
    return _channels.where((channel) => channel.searchableText.contains(query)).toList();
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
    if (_channels.isNotEmpty) {
      _state = filteredChannels.isEmpty ? RedeCanaisLoadState.empty : RedeCanaisLoadState.loaded;
    }
    notifyListeners();
  }

  void clearSearch() {
    setSearchQuery('');
  }
}
