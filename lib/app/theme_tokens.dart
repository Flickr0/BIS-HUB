import 'package:flutter/material.dart';
import 'theme_palette.dart';

class AppColors {
  // ── Brand cores (ثابتة) ──
  static const Color primaryBlue = Color(0xFF2F6BFF);
  static const Color secondaryBlue = Color(0xFF45CFFF);
  static const Color cyan = Color(0xFF2AD9FF);
  static const Color purple = Color(0xFF7B5CFF);
  static const Color gold = Color(0xFFC89A2B);

  // ── Status ──
  static const Color success = Color(0xFF1ED760);
  static const Color danger = Color(0xFFFF5A72);

  // ── Text (متحركة — تتزامن مع الباليتة النشطة) ──
  static Color textPrimary = const Color(0xFFFFFFFF);
  static Color textSecondary = const Color(0xB8FFFFFF);
  static Color textDisabled = const Color(0x66FFFFFF);

  // ── Dark Mode (تتغير حسب الباليتة) ──
  static Color bgDeep = const Color(0xFF070C1F);
  static Color bgNavy = const Color(0xFF070C1F);
  static Color cardBg = const Color(0xFF142549);
  static Color navBarBg = const Color(0xFF142549);
  static Color secondaryBg1 = const Color(0xFF0F1B3D);
  static Color secondaryBg2 = const Color(0xFF13234A);
  static Color border = const Color(0x14FFFFFF);
  static double cardOpacity = 1.0;
  static Color componentNavy = const Color(0xFF142549);

  // ── Light Mode (تتغير حسب الباليتة) ──
  static Color lightNavBarBg = const Color(0xFFF8FAFC);
  static Color lightBgDeep = const Color(0xFFF8FAFC);
  static Color lightCardBg = const Color(0xFFFFFFFF);

  // ── Palette name ──
  static String currentPaletteName = 'أزرق محيطي';

  /// تزامن كل الألوان مع الباليتة النشطة
  static void syncFromPalette(ThemePalette p, {bool isDark = true}) {
    bgDeep = p.darkBg;
    bgNavy = p.darkBgMid;
    cardBg = p.darkCard;
    navBarBg = p.darkNav;
    secondaryBg1 = p.darkBgMid;
    secondaryBg2 = p.darkCard;
    border = p.darkBorder;
    componentNavy = p.darkCard;

    textPrimary = p.darkOnSurface;
    textSecondary = p.darkOnSurface.withValues(alpha: 0.72);
    textDisabled = p.darkOnSurface.withValues(alpha: 0.40);

    lightNavBarBg = p.lightBg;
    lightBgDeep = p.lightBg;
    lightCardBg = p.lightCard;

    currentPaletteName = p.nameAr;
  }
}

class AppGradients {
  static late ThemePalette _palette;

  static void sync(ThemePalette p) {
    _palette = p;
  }

  static LinearGradient get mainBackground {
    final p = _palette;
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [p.darkBg, p.darkBgMid, p.darkBg],
      stops: const [0.0, 0.5, 1.0],
    );
  }

  static LinearGradient get cardGradient => LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [
      _palette.darkCard,
      _palette.darkBgMid,
    ],
  );

  static LinearGradient get blueButton => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      _palette.primary,
      Color.lerp(_palette.primary, _palette.secondary, 0.3)!,
    ],
  );

  static LinearGradient get fabGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      _palette.secondary,
      _palette.primary,
    ],
  );

  static LinearGradient get navSelected => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      _palette.secondary,
      _palette.primary,
    ],
  );
}

class AppShadows {
  static late ThemePalette _palette;

  static void sync(ThemePalette p) {
    _palette = p;
  }

  static List<BoxShadow> get cardShadow => [
    BoxShadow(color: Colors.black.withValues(alpha: 0.47), blurRadius: 12, offset: const Offset(0, 8)),
  ];
  static List<BoxShadow> get buttonShadow => [
    BoxShadow(color: _palette.primary.withValues(alpha: 0.25), blurRadius: 25, spreadRadius: 1),
  ];
  static const List<BoxShadow> protectedGlow = [
    BoxShadow(color: Color(0x28000000), blurRadius: 10, offset: Offset(0, 4)),
  ];
  static List<BoxShadow> get fabGlow => [
    BoxShadow(color: _palette.primary.withValues(alpha: 0.35), blurRadius: 40),
  ];
}

class AppRadius {
  static const double sm = 12.0;
  static const double card = 32.0;
  static const double button = 22.0;
  static const double search = 20.0;
  static const double input = 18.0;
}
