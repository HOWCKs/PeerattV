import 'package:flutter/services.dart';

import 'kodi_bridge_contract.dart';
import 'kodi_rpc_client.dart';
import 'kodi_types.dart';

/// Ponte Android entre o shell Flutter e o runtime Kodi isolado.
class KodiBridge implements KodiBridgeContract {
  KodiBridge({
    KodiRpcClient? rpcClient,
    MethodChannel? channel,
  })  : _rpcClient = rpcClient ?? KodiRpcClient(),
        _channel = channel ??
            const MethodChannel('com.howcks.peerattv/kodi'),
        _ownsRpcClient = rpcClient == null;

  final KodiRpcClient _rpcClient;
  final MethodChannel _channel;
  final bool _ownsRpcClient;

  /// Solicita ao Android que abra a Activity Kodi do próprio APK.
  ///
  /// Se o payload nativo ainda não foi empacotado, o Android devolve um erro
  /// real; nenhum player ou reprodução é simulado.
  Future<void> start() async {
    try {
      final started = await _channel.invokeMethod<bool>('startKodiHost');
      if (started != true) {
        throw const KodiBridgeException(
          'kodi_runtime_missing',
          'O runtime Kodi não está disponível no APK.',
        );
      }
    } on MissingPluginException {
      throw const KodiBridgeException(
        'kodi_unavailable',
        'A ponte nativa Kodi não está registrada neste Android.',
      );
    } on PlatformException catch (error) {
      throw KodiBridgeException(
        error.code,
        error.message ?? 'Não foi possível iniciar o Kodi.',
        error.details,
      );
    }
  }

  Future<bool> isAvailable() => _rpcClient.isAvailable();

  Future<List<KodiAddon>> listVideoAddons() =>
      _rpcClient.listVideoAddons();

  Future<void> openAddon(String addonId) => _rpcClient.openAddon(addonId);

  Future<bool> stopVideoPlayback() => _rpcClient.stopVideoPlayback();

  void dispose() {
    if (_ownsRpcClient) _rpcClient.dispose();
  }
}
