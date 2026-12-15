import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kThemeModeKey = 'theme_mode';

// Loaded once at startup before runApp — passed into the notifier.
final themeModeProvider =
    StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  // Initial value is injected via ThemeModeNotifier.fromPrefs() in main.dart.
  // The overrideWithValue pattern is used there; this factory is a fallback.
  return ThemeModeNotifier(ThemeMode.system, null);
});

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier(super.initial, this._prefs);

  final SharedPreferences? _prefs;

  /// Load saved preference; returns system if nothing stored.
  static ThemeMode load(SharedPreferences prefs) {
    final saved = prefs.getString(_kThemeModeKey);
    switch (saved) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    await _prefs?.setString(_kThemeModeKey, _serialize(mode));
  }

  void toggleTheme() {
    setThemeMode(state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark);
  }

  static String _serialize(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }
}
