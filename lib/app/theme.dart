import "package:flutter/material.dart";
import "package:google_fonts/google_fonts.dart";

class AppTheme {
  // --- Dark Mode Palette (Oceanic Midnight - High Contrast) ---
  static const Color darkBg = Color(0xFF03050B); // أغمق قليلاً لزيادة العمق
  static const Color darkSurface = Color(0xFF0D1424); // أفتح سيكا من الخلفية لزيادة الكونتراست
  static const Color darkSurfaceLighter = Color(0xFF161F36); // لطبقات الأزرار أو الحقول
  static const Color darkAccent = Color(0xFF3A82FF); // Electric Blue
  static const Color darkSecondary = Color(0xFF8B5CF6); // Violet
  static const Color darkOutline = Color(0xFF1E293B); // لتحديد الكروت بوضوح

  // --- Light Mode Palette (Modern Professional) ---
  static const Color lightBg = Color(0xFFF8FAFC);
  static const Color lightSurface = Colors.white;
  static const Color lightAccent = Color(0xFF2563EB); // Indigo Blue أهدى للعين في الفاتح
  static const Color lightSecondary = Color(0xFF7C3AED);

  static ThemeData light() {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: lightAccent,
      brightness: Brightness.light,
    ).copyWith(
      primary: lightAccent,
      secondary: lightSecondary,
      surface: lightSurface,
      onSurface: const Color(0xFF0F172A),
      outlineVariant: Colors.black.withAlpha(20),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: baseScheme,
      textTheme: GoogleFonts.cairoTextTheme(),
      scaffoldBackgroundColor: lightBg,
      appBarTheme: AppBarTheme(
        centerTitle: true,
        backgroundColor: Colors.transparent,
        foregroundColor: const Color(0xFF0F172A),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: GoogleFonts.cairo(
          color: const Color(0xFF0F172A),
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: const IconThemeData(color: Color(0xFF0F172A)),
      ),
      cardTheme: CardThemeData(
        color: lightSurface,
        elevation: 2,
        shadowColor: Colors.black.withAlpha(20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.black.withAlpha(12)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.black.withAlpha(20)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.black.withAlpha(20)),
        ),
      ),
    );
  }

  static ThemeData dark() {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: darkAccent,
      brightness: Brightness.dark,
    ).copyWith(
      primary: darkAccent,
      secondary: darkSecondary,
      surface: darkSurface,
      onSurface: Colors.white,
      onSurfaceVariant: Colors.white.withAlpha(160),
      outline: darkOutline,
      outlineVariant: Colors.white.withAlpha(20),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: baseScheme,
      textTheme: GoogleFonts.cairoTextTheme(ThemeData.dark().textTheme),
      scaffoldBackgroundColor: darkBg,
      iconTheme: IconThemeData(color: Colors.white.withAlpha(220)),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: GoogleFonts.cairo(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      cardTheme: CardThemeData(
        color: darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: darkOutline, width: 1.2), // حدود أوضح للكروت
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkSurfaceLighter,
        labelStyle: TextStyle(color: Colors.white.withAlpha(160)),
        hintStyle: TextStyle(color: Colors.white.withAlpha(100)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: darkOutline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: darkAccent, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: darkAccent,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: darkAccent,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
    );
  }

  // Legacy constants for compatibility
  static const Color primaryBlue = darkAccent;
  static const Color homeBg = darkBg;
  static const Color homeCard = darkSurface;
  static const Color homeCardAlt = darkSurfaceLighter;
  static const Color homeAccent = darkAccent;
}
