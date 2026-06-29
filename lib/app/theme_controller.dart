import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:hive_flutter/hive_flutter.dart";
import "theme.dart";
import "theme_palette.dart";
import "theme_tokens.dart";

class ThemeController extends ChangeNotifier {
  static const String _boxName = "settings_box";
  static const String _themeKey = "theme_mode";
  static const String _tutorialKey = "theme_tutorial_shown";
  static const String _paletteKey = "theme_palette_id";

  ThemeMode _themeMode = ThemeMode.dark;
  bool _tutorialShown = false;
  ThemePalette _palette = ThemePalette.all[0];

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  bool get tutorialShown => _tutorialShown;
  ThemePalette get palette => _palette;

  Future<void> init() async {
    final box = await Hive.openBox<dynamic>(_boxName);
    final savedMode = box.get(_themeKey, defaultValue: "dark");
    _themeMode = savedMode == "light" ? ThemeMode.light : ThemeMode.dark;
    _tutorialShown = box.get(_tutorialKey, defaultValue: false);

    final savedPaletteId = box.get(_paletteKey, defaultValue: 'ocean') as String;
    _palette = ThemePalette.all.firstWhere(
      (p) => p.id == savedPaletteId,
      orElse: () => ThemePalette.all[0],
    );

    _syncAppColors();
    _updateSystemOverlay();
    notifyListeners();
  }

  Future<void> markTutorialAsShown() async {
    _tutorialShown = true;
    notifyListeners();
    final box = await _settingsBox();
    await box.put(_tutorialKey, true);
  }

  Future<void> toggleTheme() async {
    _themeMode = _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    _updateSystemOverlay();
    notifyListeners();
    final box = await _settingsBox();
    await box.put(_themeKey, _themeMode == ThemeMode.light ? "light" : "dark");
  }

  Future<void> setPalette(ThemePalette palette) async {
    _palette = palette;
    _syncAppColors();
    notifyListeners();
    final box = await _settingsBox();
    await box.put(_paletteKey, palette.id);
  }

  void _syncAppColors() {
    AppColors.syncFromPalette(_palette, isDark: isDarkMode);
    AppGradients.sync(_palette);
    AppShadows.sync(_palette);
  }

  Future<Box<dynamic>> _settingsBox() async {
    if (Hive.isBoxOpen(_boxName)) return Hive.box<dynamic>(_boxName);
    return Hive.openBox<dynamic>(_boxName);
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
