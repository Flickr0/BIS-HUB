import "package:flutter/material.dart";
import "theme_tokens.dart";
import "theme_palette.dart";

class AppTheme {
  static ThemeData light({ThemePalette? palette}) {
    final p = palette ?? ThemePalette.all[0];
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: p.lightBg,
      colorScheme: ColorScheme.light(
        primary: p.primary,
        secondary: p.secondary,
        tertiary: p.tertiary,
        surface: p.lightCard,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: p.lightOnSurface,
        error: AppColors.danger,
        outline: p.lightBorder,
      ),
      dividerColor: p.lightBorder,
      textTheme: TextTheme(
        displayLarge: TextStyle(fontFamily: 'Cairo', color: p.lightOnSurface),
        displayMedium: TextStyle(fontFamily: 'Cairo', color: p.lightOnSurface),
        displaySmall: TextStyle(fontFamily: 'Cairo', color: p.lightOnSurface),
        headlineLarge: TextStyle(fontFamily: 'Cairo', color: p.lightOnSurface),
        headlineMedium: TextStyle(fontFamily: 'Cairo', color: p.lightOnSurface),
        headlineSmall: TextStyle(fontFamily: 'Cairo', color: p.lightOnSurface),
        titleLarge: TextStyle(fontFamily: 'Cairo', color: p.lightOnSurface),
        titleMedium: TextStyle(fontFamily: 'Cairo', color: p.lightOnSurface),
        titleSmall: TextStyle(fontFamily: 'Cairo', color: p.lightOnSurface),
        bodyLarge: TextStyle(fontFamily: 'Cairo', color: p.lightOnSurface),
        bodyMedium: TextStyle(fontFamily: 'Cairo', color: p.lightOnSurface.withAlpha(200)),
        bodySmall: TextStyle(fontFamily: 'Cairo', color: p.lightOnSurface.withAlpha(150)),
        labelLarge: TextStyle(fontFamily: 'Cairo', color: p.lightOnSurface.withAlpha(200)),
        labelSmall: TextStyle(fontFamily: 'Cairo', color: p.lightOnSurface.withAlpha(120)),
      ),
      iconTheme: IconThemeData(color: p.lightOnSurface),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        backgroundColor: Colors.transparent,
        foregroundColor: p.lightOnSurface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontFamily: 'Cairo',
          color: p.lightOnSurface,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: IconThemeData(color: p.lightOnSurface),
      ),
      cardTheme: CardThemeData(
        color: p.lightCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: p.lightBorder, width: 0.5),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.lightCard,
        labelStyle: TextStyle(color: p.lightOnSurface.withAlpha(150)),
        hintStyle: TextStyle(color: p.lightOnSurface.withAlpha(100)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(color: p.lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(color: p.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(color: p.primary, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
          elevation: 0,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.lightOnSurface,
          side: BorderSide(color: p.lightBorder),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: const CircleBorder(),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: Colors.transparent,
        selectedItemColor: p.primary,
        unselectedItemColor: p.lightOnSurface.withAlpha(100),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.lightCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(AppRadius.card))),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.lightCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.lightBgMid,
        labelStyle: TextStyle(color: p.lightOnSurface, fontSize: 13),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(100),
          side: BorderSide(color: p.lightBorder),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.lightOnSurface,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
        behavior: SnackBarBehavior.floating,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.lightCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
      ),
    );
  }

  static ThemeData dark({ThemePalette? palette}) {
    final p = palette ?? ThemePalette.all[0];
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: p.darkBg,
      colorScheme: ColorScheme.dark(
        primary: p.primary,
        secondary: p.secondary,
        tertiary: p.tertiary,
        surface: p.darkCard,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: p.darkOnSurface,
        error: AppColors.danger,
        outline: p.darkBorder,
      ),
      dividerColor: p.darkBorder,
      textTheme: TextTheme(
        displayLarge: TextStyle(fontFamily: 'Cairo', color: p.darkOnSurface),
        displayMedium: TextStyle(fontFamily: 'Cairo', color: p.darkOnSurface),
        displaySmall: TextStyle(fontFamily: 'Cairo', color: p.darkOnSurface),
        headlineLarge: TextStyle(fontFamily: 'Cairo', color: p.darkOnSurface),
        headlineMedium: TextStyle(fontFamily: 'Cairo', color: p.darkOnSurface),
        headlineSmall: TextStyle(fontFamily: 'Cairo', color: p.darkOnSurface),
        titleLarge: TextStyle(fontFamily: 'Cairo', color: p.darkOnSurface),
        titleMedium: TextStyle(fontFamily: 'Cairo', color: p.darkOnSurface),
        titleSmall: TextStyle(fontFamily: 'Cairo', color: p.darkOnSurface),
        bodyLarge: TextStyle(fontFamily: 'Cairo', color: p.darkOnSurface),
        bodyMedium: TextStyle(fontFamily: 'Cairo', color: p.darkOnSurface.withAlpha(170)),
        bodySmall: TextStyle(fontFamily: 'Cairo', color: p.darkOnSurface.withAlpha(130)),
        labelLarge: TextStyle(fontFamily: 'Cairo', color: p.darkOnSurface.withAlpha(170)),
        labelSmall: TextStyle(fontFamily: 'Cairo', color: p.darkOnSurface.withAlpha(100)),
      ),
      iconTheme: IconThemeData(color: p.darkOnSurface),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        backgroundColor: Colors.transparent,
        foregroundColor: p.darkOnSurface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontFamily: 'Cairo',
          color: p.darkOnSurface,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: IconThemeData(color: p.darkOnSurface),
      ),
      cardTheme: CardThemeData(
        color: p.darkCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: p.darkBorder, width: 1.0),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.darkBgMid,
        labelStyle: TextStyle(color: p.darkOnSurface.withAlpha(170)),
        hintStyle: TextStyle(color: p.darkOnSurface.withAlpha(100)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(color: p.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(color: p.primary, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
          elevation: 0,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.darkOnSurface,
          side: BorderSide(color: p.darkBorder),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: const CircleBorder(),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: Colors.transparent,
        selectedItemColor: p.primary,
        unselectedItemColor: p.darkOnSurface.withAlpha(100),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.darkCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(AppRadius.card))),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.darkNav,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.darkBgMid,
        labelStyle: TextStyle(color: p.darkOnSurface.withAlpha(170), fontSize: 13),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(100),
          side: BorderSide(color: p.darkBorder),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.darkCard,
        contentTextStyle: TextStyle(color: p.darkOnSurface),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
        behavior: SnackBarBehavior.floating,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.darkCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
      ),
    );
  }

  // Legacy compatibility constants
  static const Color primaryBlue = AppColors.primaryBlue;
  static const Color homeAccent = AppColors.primaryBlue;

  static Color get homeBg => AppColors.bgDeep;

  static Color get homeCard => AppColors.cardBg;

  static Color get darkBg => AppColors.bgDeep;

  static Color get lightBg => const Color(0xFFF8FAFC);
}
