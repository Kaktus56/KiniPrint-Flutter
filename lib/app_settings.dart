// Persisted with the 'app_' prefix. Filter/image state lives in AppState.
// NOTE: autoConnectEnabled intentionally stays in PrinterManager (single source of truth).
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_defaults.dart';
import 'printer/protocol_registry.dart';

class AppSettings extends ChangeNotifier {
  static const String _prefix = 'app_';

  // Light by default: the UI still has hardcoded Colors.white / grey[200] panels.
  // Dark theme will be enabled together with the settings screen.
  ThemeMode _themeMode = ThemeMode.light;
  Locale? _locale; // null = follow system
  int _seedColorValue = AppDefaults.seedColorValue;  // Colors.blue — keeps the current look
  int _surfaceSeedValue = AppDefaults.surfaceSeedValue;
  int? _previewBgValue; // null = follow the theme token
  int _heatIntensity = AppDefaults.heatIntensity; // MXW01 0xA2 payload, 0..255
  String _printerProtocolId = kDefaultProtocolId;

  bool _exactAccent = false;

  ThemeMode get themeMode => _themeMode;
  Locale? get locale => _locale;
  Color get seedColor => Color(_seedColorValue);
  Color get surfaceSeedColor => Color(_surfaceSeedValue);
  int get surfaceSeedValue => _surfaceSeedValue;
  int get seedColorValue => _seedColorValue;
  Color? get previewBackground => _previewBgValue == null ? null : Color(_previewBgValue!);
  int get heatIntensity => _heatIntensity;
  String get printerProtocolId => _printerProtocolId;
  bool get exactAccent => _exactAccent;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final themeName = prefs.getString('${_prefix}themeMode');
    _themeMode = ThemeMode.values.firstWhere(
      (m) => m.name == themeName,
      orElse: () => ThemeMode.light,
    );
    final lang = prefs.getString('${_prefix}languageCode');
    _locale = (lang == null || lang.isEmpty) ? null : Locale(lang);
    _seedColorValue = prefs.getInt('${_prefix}seedColor') ?? _seedColorValue;
    _surfaceSeedValue =
        prefs.getInt('${_prefix}surfaceSeed') ?? AppDefaults.surfaceSeedValue;
    _previewBgValue = prefs.getInt('${_prefix}previewBackground');
    _exactAccent = prefs.getBool('${_prefix}exactAccent') ?? false;
    _heatIntensity =
        (prefs.getInt('${_prefix}heatIntensity') ?? _heatIntensity).clamp(0, 255);
    _printerProtocolId =
        prefs.getString('${_prefix}printerProtocol') ?? kDefaultProtocolId;
    notifyListeners();
  }

  Future<void> setPreviewBackground(int? argb) async {
    if (_previewBgValue == argb) return;
    _previewBgValue = argb;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (argb == null) {
      await prefs.remove('${_prefix}previewBackground');
    } else {
      await prefs.setInt('${_prefix}previewBackground', argb);
    }
  }

  Future<void> setExactAccent(bool value) async {
    if (_exactAccent == value) return;
    _exactAccent = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('${_prefix}exactAccent', value);
  }

  Future<void> setThemeMode(ThemeMode value) async {
    if (_themeMode == value) return;
    _themeMode = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('${_prefix}themeMode', value.name);
  }

  Future<void> setLocale(Locale? value) async {
    if (_locale == value) return;
    _locale = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (value == null) {
      await prefs.remove('${_prefix}languageCode');
    } else {
      await prefs.setString('${_prefix}languageCode', value.languageCode);
    }
  }

  /// Takes an ARGB int so this file stays independent of Color API changes.
  /// The color picker will pass color.toARGB32().
  Future<void> setSeedColor(int argb) async {
    if (_seedColorValue == argb) return;
    _seedColorValue = argb;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('${_prefix}seedColor', argb);
  }

  Future<void> setSurfaceSeed(int argb) async {
    if (_surfaceSeedValue == argb) return;
    _surfaceSeedValue = argb;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('${_prefix}surfaceSeed', argb);
  }

  Future<void> setHeatIntensity(int value) async {
    final v = value.clamp(0, 255);
    if (_heatIntensity == v) return;
    _heatIntensity = v;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('${_prefix}heatIntensity', v);
  }

  Future<void> setPrinterProtocol(String id) async {
    if (_printerProtocolId == id) return;
    _printerProtocolId = id;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('${_prefix}printerProtocol', id);
  }
}