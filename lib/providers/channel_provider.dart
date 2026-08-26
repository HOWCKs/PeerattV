import 'package:flutter/foundation.dart';
import '../models/enriched_channel.dart';
import '../repositories/channel_repository.dart';
import '../services/iptv_api_service.dart';

enum ChannelLoadState { initial, loading, loaded, error, empty }

class ChannelProvider extends ChangeNotifier {
  final ChannelRepository _repository;

  ChannelProvider({ChannelRepository? repository})
      : _repository = repository ?? ChannelRepository(apiService: IptvApiService());

  List<EnrichedChannel> _allChannels = [];
  List<EnrichedChannel> _filteredChannels = [];
  ChannelLoadState _state = ChannelLoadState.initial;
  String? _errorMessage;
  String _searchQuery = '';
  String? _selectedCountry;
  String? _selectedCategory;
  bool _onlyHls = false;
  DateTime? _lastUpdated;

  // Getters
  List<EnrichedChannel> get allChannels => _allChannels;
  List<EnrichedChannel> get filteredChannels => _filteredChannels;
  ChannelLoadState get state => _state;
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  String? get selectedCountry => _selectedCountry;
  String? get selectedCategory => _selectedCategory;
  bool get onlyHls => _onlyHls;
  DateTime? get lastUpdated => _lastUpdated;
  bool get isLoading => _state == ChannelLoadState.loading;

  List<String> get availableCountries {
    final set = <String>{};
    for (final c in _allChannels) {
      if (c.channel.country.isNotEmpty) set.add(c.channel.country);
    }
    final list = set.toList()..sort();
    return list;
  }

  List<String> get availableCategories {
    final set = <String>{};
    for (final c in _allChannels) {
      set.addAll(c.channel.categories);
    }
    final list = set.toList()..sort();
    return list;
  }

  Future<void> loadChannels({bool forceRefresh = false}) async {
    _state = ChannelLoadState.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final channels = await _repository.getEnrichedChannels(forceRefresh: forceRefresh);
      _allChannels = channels;
      _lastUpdated = await _repository.getLastCacheTime();
      _applyFilters();

      if (_filteredChannels.isEmpty && _allChannels.isNotEmpty &&
          (_searchQuery.isNotEmpty || _selectedCountry != null || _selectedCategory != null || _onlyHls)) {
        _state = ChannelLoadState.empty;
      } else if (_allChannels.isEmpty) {
        _state = ChannelLoadState.empty;
      } else {
        _state = _filteredChannels.isEmpty ? ChannelLoadState.empty : ChannelLoadState.loaded;
      }
    } catch (e) {
      _state = ChannelLoadState.error;
      _errorMessage = e.toString();
      if (_allChannels.isNotEmpty) {
        _applyFilters();
        if (_filteredChannels.isNotEmpty) {
          _state = ChannelLoadState.loaded;
        }
      }
    }
    notifyListeners();
  }

  Future<void> retry() async {
    await loadChannels(forceRefresh: true);
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    _applyFilters();
    notifyListeners();
  }

  void setCountry(String? country) {
    _selectedCountry = country;
    _applyFilters();
    notifyListeners();
  }

  void setCategory(String? category) {
    _selectedCategory = category;
    _applyFilters();
    notifyListeners();
  }

  void setOnlyHls(bool value) {
    _onlyHls = value;
    _applyFilters();
    notifyListeners();
  }

  void clearFilters() {
    _searchQuery = '';
    _selectedCountry = null;
    _selectedCategory = null;
    _onlyHls = false;
    _applyFilters();
    notifyListeners();
  }

  void _applyFilters() {
    List<EnrichedChannel> result = List.from(_allChannels);

    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      result = result.where((e) {
        return e.channel.searchableText.contains(q);
      }).toList();
    }

    if (_selectedCountry != null && _selectedCountry!.isNotEmpty) {
      final target = _selectedCountry!.toUpperCase();
      result = result.where((e) => e.channel.country.toUpperCase() == target).toList();
    }

    if (_selectedCategory != null && _selectedCategory!.isNotEmpty) {
      result = result.where((e) => e.channel.categories.any(
            (c) => c.toLowerCase() == _selectedCategory!.toLowerCase(),
          )).toList();
    }

    if (_onlyHls) {
      result = result.where((e) => e.hasHlsStream).toList();
    }

    // Prioritize channels with HLS streams and alphabetical sort
    result.sort((a, b) {
      final aHas = a.hasHlsStream ? 0 : 1;
      final bHas = b.hasHlsStream ? 0 : 1;
      if (aHas != bHas) return aHas.compareTo(bHas);
      return a.channel.name.compareTo(b.channel.name);
    });

    _filteredChannels = result;

    if (_state != ChannelLoadState.loading) {
      if (_filteredChannels.isEmpty) {
        _state = ChannelLoadState.empty;
      } else {
        _state = ChannelLoadState.loaded;
      }
    }
  }
}
