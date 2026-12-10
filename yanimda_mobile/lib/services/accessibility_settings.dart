import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Accessibility preferences stored locally on this device.
/// This does not modify server-side data or notification settings.
class AccessibilitySettings extends ChangeNotifier {
  AccessibilitySettings._();

  static final AccessibilitySettings instance = AccessibilitySettings._();

  static const _easyModeKey = 'accessibility_easy_mode';
  static const _fontScaleKey = 'accessibility_font_scale';
  static const _highContrastKey = 'accessibility_high_contrast';

  bool _easyMode = false;
  double _fontScale = 1.0;
  bool _highContrast = false;
  bool _loaded = false;

  bool get easyMode => _easyMode;
  double get fontScale => _fontScale;
  bool get highContrast => _highContrast;
  bool get loaded => _loaded;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _easyMode = prefs.getBool(_easyModeKey) ?? false;
    _fontScale = (prefs.getDouble(_fontScaleKey) ?? 1.0).clamp(1.0, 1.5).toDouble();
    _highContrast = prefs.getBool(_highContrastKey) ?? false;
    _loaded = true;
    notifyListeners();
  }

  Future<void> setEasyMode(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_easyModeKey, enabled);
    _easyMode = enabled;
    notifyListeners();
  }

  Future<void> setFontScale(double value) async {
    final next = value.clamp(1.0, 1.5).toDouble();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_fontScaleKey, next);
    _fontScale = next;
    notifyListeners();
  }

  Future<void> setHighContrast(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_highContrastKey, enabled);
    _highContrast = enabled;
    notifyListeners();
  }
}
