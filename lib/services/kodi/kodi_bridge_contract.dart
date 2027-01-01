import 'kodi_types.dart';

/// Contrato da ponte usado pela interface e pelos testes.
abstract interface class KodiBridgeContract {
  Future<void> start();
  Future<bool> isAvailable();
  Future<List<KodiAddon>> listVideoAddons();
  Future<void> openAddon(String addonId);
  Future<bool> stopVideoPlayback();
  void dispose();
}
