import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:hive_flutter/hive_flutter.dart";
import "theme.dart";

class ThemeController extends ChangeNotifier {
  static const String _boxName = "settings_box";
  static const String _themeKey = "theme_mode";
  static const String _tutorialKey = "theme_tutorial_shown";

  ThemeMode _themeMode = ThemeMode.dark;
  bool _tutorialShown = false;

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  bool get tutorialShown => _tutorialShown;

  Future<void> init() async {
    final box = await Hive.openBox<dynamic>(_boxName);
    final savedMode = box.get(_themeKey, defaultValue: "dark");
    _themeMode = savedMode == "light" ? ThemeMode.light : ThemeMode.dark;
    _tutorialShown = box.get(_tutorialKey, defaultValue: false);
    _updateSystemOverlay();
    notifyListeners();
  }

  Future<void> markTutorialAsShown() async {
    _tutorialShown = true;
    final box = Hive.box(_boxName);
    await box.put(_tutorialKey, true);
    notifyListeners();
  }

  Future<void> toggleTheme() async {
    _themeMode = _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    final box = Hive.box(_boxName);
    await box.put(_themeKey, _themeMode == ThemeMode.light ? "light" : "dark");
    _updateSystemOverlay();
    notifyListeners();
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
