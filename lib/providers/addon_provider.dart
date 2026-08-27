/// Provider do motor de Add-ons estilo Kodi.
///
/// Gerencia repositórios adicionados pelo usuário, add-ons instalados
/// (habilitar/desabilitar/desinstalar) e a sincronização com o Gerenciador
/// de M3U (cada add-on de playlist vira/liga/desliga uma lista M3U).
library;

import 'package:flutter/foundation.dart';

import '../models/addon.dart';
import '../services/addon_service.dart';

class AddonProvider extends ChangeNotifier {
  final AddonService _service;

  AddonProvider({AddonService? service}) : _service = service ?? AddonService();

  List<AddonRepo> _repos = [];
  List<Addon> _installed = [];
  /// Conteúdo conhecido de cada repositório (add-ons disponíveis para
  /// instalação), preenchido ao adicionar/atualizar o repo.
  final Map<String, List<Addon>> _repoAddons = {};
  bool _busy = false;
  String? _lastError;
  String? _lastMessage;

  List<AddonRepo> get repos => List.unmodifiable(_repos);
  List<Addon> get installed => List.unmodifiable(_installed);
  bool get busy => _busy;
  String? get lastError => _lastError;
  String? get lastMessage => _lastMessage;

  /// Add-ons disponíveis (não necessariamente instalados) de um repositório.
  List<Addon> addonsForRepo(String repoId) => _repoAddons[repoId] ?? const [];

  bool isInstalled(String addonId) => _installed.any((a) => a.id == addonId);

  Addon? byId(String addonId) {
    for (final a in _installed) {
      if (a.id == addonId) return a;
    }
    return null;
  }

  List<Addon> installedByRepo(String repoId) =>
      _installed.where((a) => a.repoId == repoId).toList();

  /// Add-ons do catálogo ainda não instalados.
  List<AddonCatalogEntry> get availableCatalog =>
      AddonService.catalog.where((e) => !isInstalled(e.id)).toList();

  Future<void> load() async {
    _repos = await _service.loadRepos();
    _installed = await _service.loadInstalled();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Add-ons
  // ---------------------------------------------------------------------------

  /// Instala (ou atualiza) um add-on de playlist. Retorna true se instalado.
  Future<bool> installAddon(Addon addon) async {
    _installed.removeWhere((a) => a.id == addon.id);
    _installed.add(addon);
    await _service.saveInstalled(_installed);
    _lastMessage = 'Add-on "${addon.name}" instalado.';
    _lastError = null;
    notifyListeners();
    return true;
  }

  Future<void> uninstallAddon(String addonId) async {
    _installed.removeWhere((a) => a.id == addonId);
    await _service.saveInstalled(_installed);
    _lastMessage = 'Add-on desinstalado.';
    notifyListeners();
  }

  Future<void> setAddonEnabled(String addonId, bool enabled) async {
    final idx = _installed.indexWhere((a) => a.id == addonId);
    if (idx < 0) return;
    _installed[idx] = _installed[idx].copyWith(enabled: enabled);
    await _service.saveInstalled(_installed);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Repositórios
  // ---------------------------------------------------------------------------

  /// Adiciona um repositório por URL (manifest JSON ou M3U direto) e devolve
  /// os add-ons encontrados (sem instalá-los automaticamente).
  Future<List<Addon>> addRepo(String url, {String? name}) async {
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      final result = await _service.fetchRepo(url, fallbackName: name);
      if (!result.ok || result.repo == null) {
        _lastError = result.error ?? 'Não foi possível ler o repositório.';
        return [];
      }
      final repo = result.repo!;
      final existingIdx = _repos.indexWhere((r) => r.url == url || r.id == repo.id);
      if (existingIdx >= 0) {
        _repos[existingIdx] = repo.copyWith(lastRefresh: DateTime.now());
      } else {
        _repos.add(repo);
      }
      _repoAddons[repo.id] = result.addons;
      await _service.saveRepos(_repos);
      _lastMessage = 'Repositório "${repo.name}" adicionado (${result.addons.length} add-on/s).';
      return result.addons;
    } catch (e) {
      _lastError = 'Erro ao adicionar repositório: $e';
      return [];
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Re-baixa o manifest de um repositório e devolve os add-ons atuais.
  Future<List<Addon>> refreshRepo(String repoId) async {
    final repo = _repos.where((r) => r.id == repoId).firstOrNull;
    if (repo == null) return [];
    _busy = true;
    notifyListeners();
    try {
      final result = await _service.fetchRepo(repo.url, fallbackName: repo.name);
      if (!result.ok) {
        _lastError = result.error;
        return [];
      }
      if (result.repo != null) {
        final idx = _repos.indexWhere((r) => r.id == repoId);
        if (idx >= 0) {
          _repos[idx] = _repos[idx].copyWith(lastRefresh: DateTime.now());
          await _service.saveRepos(_repos);
        }
      }
      _repoAddons[repoId] = result.addons;
      return result.addons;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> removeRepo(String repoId) async {
    _repos.removeWhere((r) => r.id == repoId);
    _repoAddons.remove(repoId);
    // Desinstala também os add-ons vindos desse repositório (comportamento Kodi).
    _installed.removeWhere((a) => a.repoId == repoId);
    await _service.saveRepos(_repos);
    await _service.saveInstalled(_installed);
    notifyListeners();
  }

  /// Valores salvos do settings.xml de um add-on (credenciais etc.).
  Future<Map<String, String>> getAddonSettings(String addonId) =>
      _service.loadAddonSettings(addonId);

  Future<void> saveAddonSettings(
      String addonId, Map<String, String> values) async {
    await _service.saveAddonSettings(addonId, values);
  }

  void clearMessages() {
    _lastError = null;
    _lastMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
