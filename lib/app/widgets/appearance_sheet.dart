import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../theme_controller.dart';
import '../theme_palette.dart';
import '../theme_tokens.dart';

class AppearanceSheet extends StatelessWidget {
  const AppearanceSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final themeController = context.watch<ThemeController>();
    final palette = themeController.palette;
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = themeController.isDarkMode;

    return Container(
      padding: EdgeInsets.only(
        top: 12,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).padding.bottom + 16,
      ),
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        color: isDark ? palette.darkBg : palette.lightBg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withAlpha(40) : Colors.black.withAlpha(30),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Header
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: colorScheme.primary.withAlpha(20),
                ),
                child: Icon(Icons.palette_outlined, size: 20, color: colorScheme.primary),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('المظهر',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: isDark ? palette.darkOnSurface : palette.lightOnSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text('عدّل الألوان حسب ذوقك',
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? palette.darkOnSurface.withAlpha(160) : palette.lightOnSurface.withAlpha(160),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Brightness Toggle - pill style
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(100),
              color: isDark ? Colors.white.withAlpha(10) : Colors.black.withAlpha(6),
            ),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      if (themeController.isDarkMode) themeController.toggleTheme();
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(100),
                        color: !themeController.isDarkMode
                            ? (isDark ? Colors.white.withAlpha(20) : Colors.white)
                            : Colors.transparent,
                        boxShadow: !themeController.isDarkMode && !isDark
                            ? [BoxShadow(color: Colors.black.withAlpha(15), blurRadius: 8, offset: const Offset(0, 2))]
                            : null,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.light_mode_rounded,
                            size: 18,
                            color: !themeController.isDarkMode
                                ? colorScheme.primary
                                : (isDark ? palette.darkOnSurface.withAlpha(120) : palette.lightOnSurface.withAlpha(120)),
                          ),
                          const SizedBox(width: 6),
                          Text('فاتح', style: TextStyle(
                            fontSize: 14,
                            fontWeight: !themeController.isDarkMode ? FontWeight.w700 : FontWeight.w500,
                            color: !themeController.isDarkMode
                                ? colorScheme.primary
                                : (isDark ? palette.darkOnSurface.withAlpha(120) : palette.lightOnSurface.withAlpha(120)),
                          )),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      if (!themeController.isDarkMode) themeController.toggleTheme();
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(100),
                        color: themeController.isDarkMode
                            ? (isDark ? colorScheme.primary.withAlpha(30) : colorScheme.primary.withAlpha(15))
                            : Colors.transparent,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.dark_mode_rounded,
                            size: 18,
                            color: themeController.isDarkMode
                                ? colorScheme.primary
                                : (isDark ? palette.darkOnSurface.withAlpha(120) : palette.lightOnSurface.withAlpha(120)),
                          ),
                          const SizedBox(width: 6),
                          Text('داكن', style: TextStyle(
                            fontSize: 14,
                            fontWeight: themeController.isDarkMode ? FontWeight.w700 : FontWeight.w500,
                            color: themeController.isDarkMode
                                ? colorScheme.primary
                                : (isDark ? palette.darkOnSurface.withAlpha(120) : palette.lightOnSurface.withAlpha(120)),
                          )),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Theme grid label
          Row(
            children: [
              Text('الثيم', style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: isDark ? palette.darkOnSurface.withAlpha(180) : palette.lightOnSurface.withAlpha(180),
              )),
              const Spacer(),
              Text('${ThemePalette.all.length} ألوان', style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: isDark ? palette.darkOnSurface.withAlpha(100) : palette.lightOnSurface.withAlpha(100),
              )),
            ],
          ),
          const SizedBox(height: 12),

          // Theme grid
          ...List.generate(2, (rowIndex) {
            final start = rowIndex * 4;
            final end = (start + 4).clamp(0, ThemePalette.all.length);
            return Padding(
              padding: EdgeInsets.only(bottom: rowIndex < 1 ? 8 : 0),
              child: Row(
                children: List.generate(end - start, (colIndex) {
                  final i = start + colIndex;
                  final tp = ThemePalette.all[i];
                  final selected = themeController.palette.id == tp.id;
                  return Expanded(
                    child: _ThemeCard(
                      palette: tp,
                      selected: selected,
                      isDark: isDark,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        themeController.setPalette(tp);
                      },
                    ),
                  );
                }),
              ),
            );
          }),

          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class _ThemeCard extends StatelessWidget {
  final ThemePalette palette;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _ThemeCard({
    required this.palette,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? Colors.white.withAlpha(12) : Colors.black.withAlpha(6))
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            // Color preview pill
            Container(
              height: 48,
              decoration: BoxDecoration(
                color: isDark ? palette.darkBg : palette.lightBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: selected
                      ? palette.primary.withAlpha(180)
                      : (isDark ? palette.darkBorder : palette.lightBorder),
                  width: selected ? 2.0 : 1.0,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Row(
                  children: [
                    // Accent bar
                    Container(
                      width: 4,
                      decoration: BoxDecoration(
                        color: palette.primary,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 5),
                    // Card preview
                    Expanded(
                      child: Container(
                        height: 20,
                        decoration: BoxDecoration(
                          color: isDark ? palette.darkCard : palette.lightCard,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: isDark ? palette.darkBorder : palette.lightBorder,
                            width: 0.5,
                          ),
                        ),
                        child: Center(
                          child: Container(
                            height: 4,
                            width: 24,
                            decoration: BoxDecoration(
                              color: palette.primary.withAlpha(120),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            // Theme name
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(palette.icon, size: 10, color: palette.primary),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(
                    palette.nameAr,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected
                          ? (isDark ? palette.darkOnSurface : palette.lightOnSurface)
                          : (isDark ? palette.darkOnSurface.withAlpha(140) : palette.lightOnSurface.withAlpha(140)),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
