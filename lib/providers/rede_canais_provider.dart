import 'package:flutter/foundation.dart';

import '../models/rede_canais_channel.dart';
import '../services/rede_canais_service.dart';

typedef RedeCanaisSnapshotLoader = Future<List<RedeCanaisChannel>> Function();

enum RedeCanaisLoadState { initial, loading, loaded, error, empty }

class RedeCanaisProvider extends ChangeNotifier {
  static const String uncategorizedCategory = 'Não informado';

  final RedeCanaisService _service;
  final RedeCanaisSnapshotLoader? _snapshotLoader;

  RedeCanaisProvider({
    RedeCanaisService? service,
    RedeCanaisSnapshotLoader? snapshotLoader,
  })  : _service = service ?? RedeCanaisService(),
        _snapshotLoader = snapshotLoader;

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
    final query = normalizeRedeCanaisSearchText(_searchQuery);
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
        final normalizedSelected = normalizeRedeCanaisSearchText(selected);
        result = result.where((channel) {
          return channel.hasKnownCategory &&
              normalizeRedeCanaisSearchText(channel.category!) ==
                  normalizedSelected;
        }).toList();
      }
    }

    return List.unmodifiable(result);
  }

  Future<void> loadChannels() async {
    _state = RedeCanaisLoadState.loading;
    _errorMessage = null;
    notifyListeners();

    var snapshot = <RedeCanaisChannel>[];
    if (_snapshotLoader != null) {
      try {
        snapshot = await _snapshotLoader!();
      } catch (_) {
        snapshot = <RedeCanaisChannel>[];
      }
    }

    // Show useful metadata immediately while the online catalog is refreshed.
    if (snapshot.isNotEmpty) {
      _channels = snapshot;
      _lastUpdated = DateTime.now();
      _state = RedeCanaisLoadState.loaded;
      notifyListeners();
    }

    try {
      final liveChannels = await _service.fetchChannels();
      _channels = _mergeWithSnapshot(liveChannels, snapshot);
      _lastUpdated = DateTime.now();
      _errorMessage = null;
      _state = _channels.isEmpty
          ? RedeCanaisLoadState.empty
          : RedeCanaisLoadState.loaded;
    } catch (error) {
      if (snapshot.isNotEmpty) {
        _channels = snapshot;
        _errorMessage =
            'Catálogo online indisponível. Exibindo metadados salvos.';
        _state = RedeCanaisLoadState.loaded;
      } else {
        _errorMessage = error.toString();
        _state = _channels.isEmpty
            ? RedeCanaisLoadState.error
            : RedeCanaisLoadState.loaded;
      }
    }
    notifyListeners();
  }

  List<RedeCanaisChannel> _mergeWithSnapshot(
    List<RedeCanaisChannel> liveChannels,
    List<RedeCanaisChannel> snapshot,
  ) {
    if (snapshot.isEmpty) return liveChannels;

    final byPage = <String, RedeCanaisChannel>{
      for (final channel in snapshot) channel.pageUrl: channel,
    };
    final byName = <String, RedeCanaisChannel>{
      for (final channel in snapshot)
        normalizeRedeCanaisSearchText(channel.name): channel,
    };

    for (final live in liveChannels) {
      final metadata = byPage[live.pageUrl] ??
          byName[normalizeRedeCanaisSearchText(live.name)];
      if (metadata == null) {
        byPage[live.pageUrl] = live;
        continue;
      }

      if (metadata.pageUrl != live.pageUrl) {
        byPage.remove(metadata.pageUrl);
      }
      byPage[live.pageUrl] = live.copyWith(
        logoUrl: live.logoUrl ?? metadata.logoUrl,
        number: live.number ?? metadata.number,
        category: live.category ?? metadata.category,
        description: live.description ?? metadata.description,
        etv: live.etv ?? metadata.etv,
        iframeUrl: live.iframeUrl ?? metadata.iframeUrl,
        authorizedHlsUrl: live.authorizedHlsUrl ?? metadata.authorizedHlsUrl,
        verified: live.verified ?? metadata.verified,
      );
    }

    final result = byPage.values.toList();
    result.sort((a, b) {
      final aNumber = int.tryParse(a.number ?? '');
      final bNumber = int.tryParse(b.number ?? '');
      if (aNumber != null && bNumber != null) {
        final byNumber = aNumber.compareTo(bNumber);
        if (byNumber != 0) return byNumber;
      } else if (aNumber != null) {
        return -1;
      } else if (bNumber != null) {
        return 1;
      }
      return a.name.compareTo(b.name);
    });
    return result;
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
