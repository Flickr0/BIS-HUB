import 'package:flutter/material.dart';

/// A complete color palette for one theme (supports both light & dark).
class ThemePalette {
  final String id;
  final String nameAr;
  final String nameEn;
  final IconData icon;
  final bool isDarkByDefault;

  // ── Core accent ──
  final Color primary;
  final Color secondary;
  final Color tertiary;

  // ── Dark mode ──
  final Color darkBg;
  final Color darkBgMid;
  final Color darkCard;
  final Color darkNav;
  final Color darkBorder;
  final Color darkOnSurface;

  // ── Light mode ──
  final Color lightBg;
  final Color lightBgMid;
  final Color lightCard;
  final Color lightBorder;
  final Color lightOnSurface;

  const ThemePalette({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    this.icon = Icons.palette_outlined,
    this.isDarkByDefault = true,
    required this.primary,
    required this.secondary,
    required this.tertiary,
    required this.darkBg,
    required this.darkBgMid,
    required this.darkCard,
    required this.darkNav,
    required this.darkBorder,
    required this.darkOnSurface,
    required this.lightBg,
    required this.lightBgMid,
    required this.lightCard,
    required this.lightBorder,
    required this.lightOnSurface,
  });

  static const List<ThemePalette> all = [
    // ── 1) Ocean Blue ──
    ThemePalette(
      id: 'ocean',
      nameAr: 'أزرق محيطي',
      nameEn: 'Ocean Blue',
      icon: Icons.water_drop_rounded,
      primary: Color(0xFF2F6BFF),
      secondary: Color(0xFF45CFFF),
      tertiary: Color(0xFF2AD9FF),
      darkBg: Color(0xFF0A1428),
      darkBgMid: Color(0xFF0F2042),
      darkCard: Color(0xFF162D56),
      darkNav: Color(0xFF162D56),
      darkBorder: Color(0x1AFFFFFF),
      darkOnSurface: Color(0xFFF0F4FF),
      lightBg: Color(0xFFF0F7FF),
      lightBgMid: Color(0xFFE6F0FF),
      lightCard: Color(0xFFFFFFFF),
      lightBorder: Color(0xFFDCE8F5),
      lightOnSurface: Color(0xFF1A2332),
    ),

    // ── 2) Emerald Green ──
    ThemePalette(
      id: 'emerald',
      nameAr: 'زمردي',
      nameEn: 'Emerald Green',
      icon: Icons.eco_rounded,
      primary: Color(0xFF00B894),
      secondary: Color(0xFF55EFC4),
      tertiary: Color(0xFF81ECEC),
      darkBg: Color(0xFF0A1E16),
      darkBgMid: Color(0xFF0F2B20),
      darkCard: Color(0xFF153829),
      darkNav: Color(0xFF153829),
      darkBorder: Color(0x1AFFFFFF),
      darkOnSurface: Color(0xFFF0FEF5),
      lightBg: Color(0xFFF0FDF5),
      lightBgMid: Color(0xFFE6F5EC),
      lightCard: Color(0xFFFFFFFF),
      lightBorder: Color(0xFFDCE8E1),
      lightOnSurface: Color(0xFF1A2E22),
    ),

    // ── 3) Royal Purple ──
    ThemePalette(
      id: 'royal',
      nameAr: 'بنفسجي ملكي',
      nameEn: 'Royal Purple',
      icon: Icons.diamond_rounded,
      primary: Color(0xFF7C3AED),
      secondary: Color(0xFFA78BFA),
      tertiary: Color(0xFFC4B5FD),
      darkBg: Color(0xFF110D23),
      darkBgMid: Color(0xFF1B1535),
      darkCard: Color(0xFF261E45),
      darkNav: Color(0xFF261E45),
      darkBorder: Color(0x1AFFFFFF),
      darkOnSurface: Color(0xFFF5F0FF),
      lightBg: Color(0xFFF8F5FF),
      lightBgMid: Color(0xFFF2EDFE),
      lightCard: Color(0xFFFFFFFF),
      lightBorder: Color(0xFFE8E2F5),
      lightOnSurface: Color(0xFF201A33),
    ),

    // ── 4) Sunset Orange ──
    ThemePalette(
      id: 'sunset',
      nameAr: 'غروب برتقالي',
      nameEn: 'Sunset Orange',
      icon: Icons.wb_sunny_rounded,
      primary: Color(0xFFF97316),
      secondary: Color(0xFFFB923C),
      tertiary: Color(0xFFFCD34D),
      darkBg: Color(0xFF1E130C),
      darkBgMid: Color(0xFF2C1D13),
      darkCard: Color(0xFF3B281A),
      darkNav: Color(0xFF3B281A),
      darkBorder: Color(0x1AFFFFFF),
      darkOnSurface: Color(0xFFFFF8F0),
      lightBg: Color(0xFFFFF8F0),
      lightBgMid: Color(0xFFFFF0E0),
      lightCard: Color(0xFFFFFFFF),
      lightBorder: Color(0xFFF5E8D8),
      lightOnSurface: Color(0xFF33261A),
    ),

    // ── 5) Sakura Pink ──
    ThemePalette(
      id: 'sakura',
      nameAr: 'ساكورا وردي',
      nameEn: 'Sakura Pink',
      icon: Icons.park_rounded,
      primary: Color(0xFFE84393),
      secondary: Color(0xFFFD79A8),
      tertiary: Color(0xFFFFB8D0),
      darkBg: Color(0xFF1E0E1A),
      darkBgMid: Color(0xFF2D1626),
      darkCard: Color(0xFF3D1E33),
      darkNav: Color(0xFF3D1E33),
      darkBorder: Color(0x1AFFFFFF),
      darkOnSurface: Color(0xFFFFF0F5),
      lightBg: Color(0xFFFFF5F9),
      lightBgMid: Color(0xFFFFEDF3),
      lightCard: Color(0xFFFFFFFF),
      lightBorder: Color(0xFFF5E0E8),
      lightOnSurface: Color(0xFF331A28),
    ),

    // ── 6) Midnight Blue ──
    ThemePalette(
      id: 'midnight',
      nameAr: 'أزرق منتصف الليل',
      nameEn: 'Midnight Blue',
      icon: Icons.nights_stay_rounded,
      primary: Color(0xFF4B6BFB),
      secondary: Color(0xFF6C8CFF),
      tertiary: Color(0xFF9DB0FF),
      darkBg: Color(0xFF0C1024),
      darkBgMid: Color(0xFF141A38),
      darkCard: Color(0xFF1C244A),
      darkNav: Color(0xFF1C244A),
      darkBorder: Color(0x1AFFFFFF),
      darkOnSurface: Color(0xFFF0F3FF),
      lightBg: Color(0xFFF2F5FF),
      lightBgMid: Color(0xFFE8EDFF),
      lightCard: Color(0xFFFFFFFF),
      lightBorder: Color(0xFFDCE3F5),
      lightOnSurface: Color(0xFF1A2033),
    ),

    // ── 7) Forest ──
    ThemePalette(
      id: 'forest',
      nameAr: 'غابة',
      nameEn: 'Forest',
      icon: Icons.forest_rounded,
      primary: Color(0xFF059669),
      secondary: Color(0xFF34D399),
      tertiary: Color(0xFFA7F3D0),
      darkBg: Color(0xFF0B1F14),
      darkBgMid: Color(0xFF112E1D),
      darkCard: Color(0xFF183D27),
      darkNav: Color(0xFF183D27),
      darkBorder: Color(0x1AFFFFFF),
      darkOnSurface: Color(0xFFF0FEF5),
      lightBg: Color(0xFFF0FDF6),
      lightBgMid: Color(0xFFE6F5EC),
      lightCard: Color(0xFFFFFFFF),
      lightBorder: Color(0xFFDCE8E2),
      lightOnSurface: Color(0xFF1A2E24),
    ),

    // ── 8) Arctic ──
    ThemePalette(
      id: 'arctic',
      nameAr: 'قطبي',
      nameEn: 'Arctic',
      icon: Icons.ac_unit_rounded,
      primary: Color(0xFF2563EB),
      secondary: Color(0xFF60A5FA),
      tertiary: Color(0xFF93C5FD),
      darkBg: Color(0xFF0E1628),
      darkBgMid: Color(0xFF16233D),
      darkCard: Color(0xFF1E3052),
      darkNav: Color(0xFF1E3052),
      darkBorder: Color(0x1AFFFFFF),
      darkOnSurface: Color(0xFFF0F6FF),
      lightBg: Color(0xFFF8FAFC),
      lightBgMid: Color(0xFFF1F5F9),
      lightCard: Color(0xFFFFFFFF),
      lightBorder: Color(0xFFE2E8F0),
      lightOnSurface: Color(0xFF1E293B),
    ),
  ];
}
