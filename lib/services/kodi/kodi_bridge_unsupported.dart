import 'kodi_bridge_contract.dart';
import 'kodi_diagnostics.dart';
import 'kodi_types.dart';

/// Implementação para web e outras plataformas sem runtime Android Kodi.
///
/// Propositalmente não faz requisições para localhost nem simula disponibilidade.
class KodiBridge implements KodiBridgeContract {
  KodiBridge({KodiDiagnosticStore? diagnostics});

  Future<bool> isAvailable() async => false;

  Future<void> start() async {
    throw const KodiBridgeException(
      'unsupported_platform',
      'O Kodi isolado está disponível somente na versão Android.',
    );
  }

  Future<List<KodiAddon>> listVideoAddons() async {
    throw const KodiBridgeException(
      'unsupported_platform',
      'A listagem Kodi requer o runtime Android.',
    );
  }

  Future<void> openAddon(String addonId) async {
    throw const KodiBridgeException(
      'unsupported_platform',
      'A execução de add-ons Kodi requer o runtime Android.',
    );
  }

  Future<bool> stopVideoPlayback() async {
    throw const KodiBridgeException(
      'unsupported_platform',
      'O controle Kodi requer o runtime Android.',
    );
  }

  void dispose() {}
}
