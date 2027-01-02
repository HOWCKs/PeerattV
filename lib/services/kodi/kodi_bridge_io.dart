import 'package:flutter/services.dart';

import 'kodi_bridge_contract.dart';
import 'kodi_diagnostics.dart';
import 'kodi_rpc_client.dart';
import 'kodi_types.dart';

/// Ponte Android entre o shell Flutter e o runtime Kodi isolado.
class KodiBridge implements KodiBridgeContract {
  factory KodiBridge({
    KodiRpcClient? rpcClient,
    MethodChannel? channel,
    KodiDiagnosticStore? diagnostics,
  }) {
    final store = diagnostics ?? KodiDiagnosticStore();
    return KodiBridge._(
      rpcClient: rpcClient ?? KodiRpcClient(diagnostics: store),
      diagnostics: store,
      channel: channel ?? const MethodChannel('com.howcks.peerattv/kodi'),
      ownsRpcClient: rpcClient == null,
      ownsDiagnostics: diagnostics == null,
    );
  }

  KodiBridge._({
    required KodiRpcClient rpcClient,
    required KodiDiagnosticStore diagnostics,
    required MethodChannel channel,
    required bool ownsRpcClient,
    required bool ownsDiagnostics,
  })  : _rpcClient = rpcClient,
        _diagnostics = diagnostics,
        _channel = channel,
        _ownsRpcClient = ownsRpcClient,
        _ownsDiagnostics = ownsDiagnostics;

  final KodiRpcClient _rpcClient;
  final KodiDiagnosticStore _diagnostics;
  final MethodChannel _channel;
  final bool _ownsRpcClient;
  final bool _ownsDiagnostics;

  /// Solicita ao Android que abra a Activity Kodi do próprio APK.
  ///
  /// Se o payload nativo ainda não foi empacotado, o Android devolve um erro
  /// real; nenhum player ou reprodução é simulado.
  Future<void> start() async {
    try {
      _diagnostics.runtimeStatus(false, message: 'Abrindo o runtime Kodi...');
      final started = await _channel.invokeMethod<bool>('startKodiHost');
      if (started != true) {
        throw const KodiBridgeException(
          'kodi_runtime_missing',
          'O runtime Kodi não está disponível no APK.',
        );
      }
      _diagnostics.recordInfo('startKodiHost', 'Activity Kodi solicitada.');
    } on MissingPluginException {
      final error = const KodiBridgeException(
        'kodi_unavailable',
        'A ponte nativa Kodi não está registrada neste Android.',
      );
      _diagnostics.recordError(error, operation: 'start');
      throw error;
    } on PlatformException catch (error) {
      final bridgeError = KodiBridgeException(
        error.code,
        error.message ?? 'Não foi possível iniciar o Kodi.',
        error.details,
      );
      _diagnostics.recordError(bridgeError, operation: 'start');
      throw bridgeError;
    } catch (error) {
      _diagnostics.recordError(error, operation: 'start');
      rethrow;
    }
  }

  Future<bool> isAvailable() => _rpcClient.isAvailable();

  Future<List<KodiAddon>> listVideoAddons() =>
      _rpcClient.listVideoAddons();

  Future<void> openAddon(String addonId) => _rpcClient.openAddon(addonId);

  Future<bool> stopVideoPlayback() => _rpcClient.stopVideoPlayback();

  void dispose() {
    if (_ownsRpcClient) _rpcClient.dispose();
    if (_ownsDiagnostics) _diagnostics.dispose();
  }
}
