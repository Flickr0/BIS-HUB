import "package:flutter/material.dart";
import "package:bis_alazhar/app/theme_tokens.dart";
import "package:bis_alazhar/core/utils/app_responsive.dart";

class AdminStatCard extends StatelessWidget {
  const AdminStatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.gradient,
    this.subtitle,
    this.onTap,
  });

  final String title;
  final String value;
  final IconData icon;
  final List<Color> gradient;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.card),
          gradient: isDark ? AppGradients.cardGradient : LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [colorScheme.surface, Color.lerp(colorScheme.surface, gradient.first, 0.05)!],
          ),
          border: Border.all(
            color: isDark ? colorScheme.onSurface.withAlpha(30) : colorScheme.onSurface.withAlpha(15),
          ),
          boxShadow: isDark ? AppShadows.cardShadow : [
            BoxShadow(
              color: Colors.black.withAlpha(18),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        padding: EdgeInsets.all(context.rs(18, min: 14, max: 22)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: context.rs(44, min: 38, max: 50),
                  height: context.rs(44, min: 38, max: 50),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(context.rs(16, min: 12, max: 18)),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: gradient,
                    ),
                  ),
                  child: Icon(icon, color: Colors.white, size: context.rs(22, min: 19, max: 25)),
                ),
                const Spacer(),
                if (onTap != null)
                  Icon(Icons.arrow_forward_ios_rounded, size: context.rs(14, min: 12, max: 16), color: colorScheme.onSurface.withAlpha(80)),
              ],
            ),
            SizedBox(height: context.rs(16, min: 12, max: 20)),
            Text(
              value,
              style: TextStyle(
                color: colorScheme.onSurface,
                fontSize: context.sp(30, min: 24, max: 34),
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: context.rs(4, min: 2, max: 6)),
            Text(
              title,
              style: TextStyle(
                color: colorScheme.onSurface.withAlpha(160),
                fontSize: context.sp(14, min: 12, max: 15),
                fontWeight: FontWeight.w600,
              ),
            ),
            if (subtitle != null) ...[
              SizedBox(height: context.rs(4, min: 2, max: 6)),
              Text(
                subtitle!,
                style: TextStyle(
                  color: gradient.last.withAlpha(190),
                  fontSize: context.sp(12, min: 10, max: 13),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
