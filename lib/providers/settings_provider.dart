/// Preferências gerais do app (haptics, tema, acessibilidade).
///
/// Base para o Pacote A (haptics) e para os próximos pacotes (OLED, fontes,
/// sons de navegação no Pacote C).
library;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/haptics.dart';

class SettingsProvider extends ChangeNotifier {
  static const String _hapticsKey = 'settings_haptics_enabled';

  bool _hapticsEnabled = true;
  bool _loaded = false;

  bool get hapticsEnabled => _hapticsEnabled;
  bool get loaded => _loaded;

  Future<void> load() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      _hapticsEnabled = prefs.getBool(_hapticsKey) ?? true;
    } catch (_) {
      _hapticsEnabled = true;
    }
    Haptics.enabled = _hapticsEnabled;
    _loaded = true;
    notifyListeners();
  }

  Future<void> setHapticsEnabled(bool value) async {
    _hapticsEnabled = value;
    Haptics.enabled = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_hapticsKey, value);
    } catch (_) {}
  }
}
