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

    // ── 6) Obsidian ──
    ThemePalette(
      id: 'obsidian',
      nameAr: 'سبج',
      nameEn: 'Obsidian',
      icon: Icons.dark_mode_rounded,
      primary: Color(0xFF6B7280),
      secondary: Color(0xFF9CA3AF),
      tertiary: Color(0xFFD1D5DB),
      darkBg: Color(0xFF0B0B0F),
      darkBgMid: Color(0xFF121216),
      darkCard: Color(0xFF1A1A22),
      darkNav: Color(0xFF0D0D11),
      darkBorder: Color(0x1AFFFFFF),
      darkOnSurface: Color(0xFFF0F0F5),
      lightBg: Color(0xFFF8F8FA),
      lightBgMid: Color(0xFFF0F0F4),
      lightCard: Color(0xFFFFFFFF),
      lightBorder: Color(0xFFE4E4EC),
      lightOnSurface: Color(0xFF1A1A22),
    ),
  ];
}
