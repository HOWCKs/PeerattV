/// Preferências gerais do app (haptics, tema, acessibilidade).
///
/// Base para o Pacote A (haptics) e para os próximos pacotes (OLED, fontes,
/// sons de navegação no Pacote C).
library;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/haptics.dart';
import '../utils/nav_sounds.dart';

enum AppThemeMode { dark, oled }

class SettingsProvider extends ChangeNotifier {
  static const String _hapticsKey = 'settings_haptics_enabled';
  static const String _oledKey = 'settings_oled';
  static const String _fontScaleKey = 'settings_font_scale';
  static const String _soundsKey = 'settings_nav_sounds';

  bool _hapticsEnabled = true;
  bool _oledEnabled = false;
  double _fontScale = 1.0; // 0.85 | 1.0 | 1.15 | 1.3
  bool _navSounds = false;
  bool _loaded = false;

  bool get hapticsEnabled => _hapticsEnabled;
  bool get oledEnabled => _oledEnabled;
  double get fontScale => _fontScale;
  bool get navSounds => _navSounds;
  bool get loaded => _loaded;

  AppThemeMode get themeMode =>
      _oledEnabled ? AppThemeMode.oled : AppThemeMode.dark;

  Future<void> load() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      _hapticsEnabled = prefs.getBool(_hapticsKey) ?? true;
      _oledEnabled = prefs.getBool(_oledKey) ?? false;
      _fontScale = prefs.getDouble(_fontScaleKey) ?? 1.0;
      _navSounds = prefs.getBool(_soundsKey) ?? false;
    } catch (_) {
      _hapticsEnabled = true;
    }
    Haptics.enabled = _hapticsEnabled;
    NavSounds.enabled = _navSounds;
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

  Future<void> setOledEnabled(bool value) async {
    _oledEnabled = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_oledKey, value);
    } catch (_) {}
  }

  Future<void> setFontScale(double value) async {
    _fontScale = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_fontScaleKey, value);
    } catch (_) {}
  }

  Future<void> setNavSounds(bool value) async {
    _navSounds = value;
    NavSounds.enabled = value;
    if (value) NavSounds.tick();
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_soundsKey, value);
    } catch (_) {}
  }
}
