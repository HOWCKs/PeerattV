/// Estado de licença/trial do app.
///
/// Estados: checking → unlocked (trial ativo OU licença válida) / locked
/// (mostra tela de ativação). Enquanto o trial está ativo, um ticker de 1s
/// atualiza o restante — quando zera, o app é bloqueado na hora.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/license_service.dart';

enum LicenseStatus { checking, unlocked, locked }

class LicenseProvider extends ChangeNotifier {
  final LicenseService _service = LicenseService();
  Timer? _ticker;

  LicenseStatus _status = LicenseStatus.checking;
  bool _trialStarted = false;
  Duration _trialRemaining = Duration.zero;
  LicenseInfo? _license;
  String? _deviceId;

  LicenseStatus get status => _status;
  bool get trialStarted => _trialStarted;
  Duration get trialRemaining => _trialRemaining;
  LicenseInfo? get license => _license;
  String? get deviceId => _deviceId;
  bool get isTrialActive => _status == LicenseStatus.unlocked && _trialStarted;

  Future<void> load() async {
    _deviceId = await _service.getOrCreateDeviceId();
    await refresh();
  }

  Future<void> refresh() async {
    final now = DateTime.now();
    _trialStarted = await _service.isTrialStarted();
    _license = await _service.loadLicense();
    final licensed = await _service.isLicensed(now);
    final trialActive = await _service.isTrialActive(now);

    if (licensed) {
      _status = LicenseStatus.unlocked;
      _ticker?.cancel();
    } else if (trialActive) {
      _status = LicenseStatus.unlocked;
      _trialRemaining = await _service.trialRemaining(now);
      _startTicker();
    } else {
      _status = LicenseStatus.locked;
      _trialRemaining = Duration.zero;
      _ticker?.cancel();
    }
    notifyListeners();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) async {
      final remaining =
          await _service.trialRemaining(DateTime.now());
      _trialRemaining = remaining;
      if (remaining <= Duration.zero) {
        await refresh(); // corta o acesso na hora
        return;
      }
      notifyListeners();
    });
  }

  Future<void> startTrial() async {
    await _service.startTrial();
    await refresh();
  }

  /// Retorna true se ativou com sucesso.
  Future<bool> activate(String code) async {
    final lic = await _service.activate(code);
    if (lic == null) return false;
    _license = lic;
    _status = LicenseStatus.unlocked;
    _ticker?.cancel();
    notifyListeners();
    return true;
  }

  Future<void> adminReset() async {
    await _service.resetAll();
    await load();
  }

  Future<List<LeadEntry>> leads() => _service.leads();

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}
