import "dart:async";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:shared_preferences/shared_preferences.dart";
import "theme.dart";
import "theme_palette.dart";
import "theme_tokens.dart";

class ThemeController extends ChangeNotifier {
  static const String _themeKey = "theme_mode";
  static const String _paletteKey = "theme_palette_id";
  static const String _hintSeenKey = "theme_hint_seen";

  ThemeMode _themeMode = ThemeMode.dark;
  bool _hintSeen = false;
  ThemePalette _palette = ThemePalette.all.firstWhere(
    (p) => p.id == 'obsidian',
    orElse: () => ThemePalette.all[0],
  );

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  bool get hintSeen => _hintSeen;
  ThemePalette get palette => _palette;

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Theme mode
      final savedMode = prefs.getString(_themeKey) ?? "dark";
      _themeMode = savedMode == "light" ? ThemeMode.light : ThemeMode.dark;

      // Hint seen
      _hintSeen = prefs.getBool(_hintSeenKey) ?? false;

      // Palette (with migration)
      final savedPaletteId = prefs.getString(_paletteKey) ?? 'obsidian';
      final migratedId = _migrateOldTheme(savedPaletteId);
      if (migratedId != savedPaletteId) {
        unawaited(prefs.setString(_paletteKey, migratedId));
      }
      _palette = ThemePalette.all.firstWhere(
        (p) => p.id == migratedId,
        orElse: () => ThemePalette.all[0],
      );
    } catch (e) {
      debugPrint("ThemeController.init fallback error: $e");
      // Keep defaults on any failure
    }

    // Always sync colors, even if storage failed (defaults used)
    _syncAppColors();
    _updateSystemOverlay();
    notifyListeners();
  }

  Future<void> markHintAsSeen() async {
    _hintSeen = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_hintSeenKey, true);
    } catch (e) {
      debugPrint("markHintAsSeen error: $e");
    }
  }

  Future<void> toggleTheme() async {
    _themeMode = _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    _updateSystemOverlay();
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_themeKey, _themeMode == ThemeMode.light ? "light" : "dark");
    } catch (e) {
      debugPrint("toggleTheme error: $e");
    }
  }

  Future<void> setPalette(ThemePalette palette) async {
    _palette = palette;
    _syncAppColors();
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_paletteKey, palette.id);
    } catch (e) {
      debugPrint("setPalette error: $e");
    }
  }

  /// Maps removed theme IDs to their replacements for seamless migration.
  static String _migrateOldTheme(String id) {
    switch (id) {
      case 'midnight':
      case 'arctic':
        return 'ocean';
      case 'forest':
        return 'emerald';
      default:
        return id;
    }
  }

  void _syncAppColors() {
    AppColors.syncFromPalette(_palette, isDark: isDarkMode);
    AppGradients.sync(_palette);
    AppShadows.sync(_palette);
  }

  void _updateSystemOverlay() {
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDarkMode ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: isDarkMode ? AppTheme.darkBg : AppTheme.lightBg,
        systemNavigationBarIconBrightness: isDarkMode ? Brightness.light : Brightness.dark,
      ),
    );
  }
}
