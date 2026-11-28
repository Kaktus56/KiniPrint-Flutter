import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'app_defaults.dart';

class SettingsManager {
  static const String _prefix = 'ui_settings_';

  static Future<Map<String, dynamic>> load() async {
    final prefs = await SharedPreferences.getInstance();

    // Загружаем состояния раскрытия (как Map)
    Map<String, bool> expandedStates = {};
    final expandedJson = prefs.getString('${_prefix}expandedStates');
    if (expandedJson != null) {
      try {
        final Map<String, dynamic> decoded = jsonDecode(expandedJson);
        expandedStates = decoded.map((key, value) => MapEntry(key, value as bool));
      } catch (e) {
        debugPrint('Ошибка загрузки состояний секций: $e');
      }
    }

    return {
      'brightness': prefs.getDouble('${_prefix}brightness') ?? AppDefaults.brightness,
      'contrast': prefs.getDouble('${_prefix}contrast') ?? AppDefaults.contrast,
      'threshold': prefs.getInt('${_prefix}threshold') ?? AppDefaults.threshold,
      'useDithering': prefs.getBool('${_prefix}useDithering') ?? AppDefaults.useDithering,
      'isWhiteBackground': prefs.getBool('${_prefix}isWhiteBackground') ?? AppDefaults.isWhiteBackground,
      'rotation': prefs.getDouble('${_prefix}rotation') ?? AppDefaults.rotation,
      'scale': prefs.getDouble('${_prefix}scale') ?? AppDefaults.scale,
      'invert': prefs.getBool('${_prefix}invert') ?? AppDefaults.invert,
      'blur': prefs.getDouble('${_prefix}blur') ?? AppDefaults.blur,
      'sobel': prefs.getDouble('${_prefix}sobel') ?? AppDefaults.sobel,
      'edgeEnhance': prefs.getBool('${_prefix}edgeEnhance') ?? AppDefaults.edgeEnhance,
      'offsetX': prefs.getDouble('${_prefix}offsetX') ?? AppDefaults.offsetX,
      'offsetY': prefs.getDouble('${_prefix}offsetY') ?? AppDefaults.offsetY,
      'cropLeft': prefs.getDouble('${_prefix}cropLeft') ?? AppDefaults.cropLeft,
      'cropRight': prefs.getDouble('${_prefix}cropRight') ?? AppDefaults.cropRight,
      'cropTop': prefs.getDouble('${_prefix}cropTop') ?? AppDefaults.cropTop,
      'cropBottom': prefs.getDouble('${_prefix}cropBottom') ?? AppDefaults.cropBottom,
      'flipH': prefs.getBool('${_prefix}flipH') ?? AppDefaults.flipHorizontal,
      'flipV': prefs.getBool('${_prefix}flipV') ?? AppDefaults.flipVertical,
      'isCropEnabled': prefs.getBool('${_prefix}isCropEnabled') ?? false,
      'isPatternEnabled': prefs.getBool('${_prefix}isPatternEnabled') ?? AppDefaults.isPatternEnabled,
      'patternCols': prefs.getInt('${_prefix}patternCols') ?? AppDefaults.patternCols,
      'patternRows': prefs.getInt('${_prefix}patternRows') ?? AppDefaults.patternRows,
      'patternSpacing': prefs.getDouble('${_prefix}patternSpacing') ?? AppDefaults.patternSpacing,
      'fontSize': prefs.getDouble('${_prefix}fontSize') ?? AppDefaults.fontSize,
      'isTransformEnabled': prefs.getBool('${_prefix}isTransformEnabled') ?? true,
      'isFiltersEnabled': prefs.getBool('${_prefix}isFiltersEnabled') ?? true,
      'isBinarizeEnabled': prefs.getBool('${_prefix}isBinarizeEnabled') ?? true,
      'brushSize': prefs.getDouble('${_prefix}brushSize') ?? AppDefaults.brushSize,
      'brushColorIsBlack': prefs.getBool('${_prefix}brushColorIsBlack') ?? AppDefaults.brushColorIsBlack,
      'textAlign': prefs.getString('${_prefix}textAlign') ?? AppDefaults.textAlign.name, // TextAlign.left.name
      'expandedStates': expandedStates,
    };
  }

  static Future<void> save(Map<String, dynamic> s) async {
    final prefs = await SharedPreferences.getInstance();
    for (final entry in s.entries) {
      final k = '$_prefix${entry.key}';
      final v = entry.value;
      if (v is bool) {
        await prefs.setBool(k, v);
      } else if (v is int) await prefs.setInt(k, v);
      else if (v is double) await prefs.setDouble(k, v);
      else if (v is String) await prefs.setString(k, v);
      else if (v is Map<String, bool>) {
        // Сохраняем как JSON
        await prefs.setString(k, jsonEncode(v));
      }
    }
  }

  // Пригодится позже для кнопки «Сброс всего»
  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys().where((k) => k.startsWith(_prefix));
    for (final k in keys) {
      await prefs.remove(k);
    }
  }
}