import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:bis_alazhar/app/theme_tokens.dart';
import 'package:bis_alazhar/core/utils/app_responsive.dart';

import 'home_helpers.dart';

/// Paints a hand-drawn arc stroke wrapping ~140° around the icon.
/// Uses a slight wobble and varying thickness to simulate a marker/paintbrush feel.
class _HandDrawnArcPainter extends CustomPainter {
  const _HandDrawnArcPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final rectify = Rect.fromCircle(center: center, radius: radius);

    // ── Hand-drawn effect: 3 overlapping strokes with slight offsets ──
    for (int i = 0; i < 3; i++) {
      final offsetX = (i - 1) * 1.2;
      final offsetY = (i - 1) * 0.6;
      final shiftCenter = Offset(center.dx + offsetX, center.dy + offsetY);
      final shiftRect = Rect.fromCircle(center: shiftCenter, radius: radius);

      final paint = Paint()
        ..color = color.withAlpha(45 - i * 8) // staggered opacity
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8 - i * 0.4 // varying thickness per pass
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        shiftRect,
        200 * math.pi / 180,
        140 * math.pi / 180,
        false,
        paint,
      );
    }

    // ── One last thin crisp pass on top for definition ──
    final finePaint = Paint()
      ..color = color.withAlpha(55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      rectify,
      200 * math.pi / 180,
      140 * math.pi / 180,
      false,
      finePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _HandDrawnArcPainter old) =>
      old.color != color || old.radius != radius;
}

class ActionCard extends StatelessWidget {
  const ActionCard({
    super.key,
    required this.title,
    required this.subtitle,
    this.icon,
    this.assetIcon,
    required this.iconColor,
    required this.onTap,
  }) : assert(icon != null || assetIcon != null);

  final String title;
  final String subtitle;
  final IconData? icon;
  final String? assetIcon;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final compact = isCompactHomeWidth(context) || isWebHomeLayout(context);
    final itemHeight = context.rs(84, min: 72, max: 92);
    final cardRadius = context.rs(32, min: 20, max: 34);
    final tapRadius = context.rs(34, min: 24, max: 38);

    return FractionallySizedBox(
      widthFactor: compact ? 1.0 : 0.97,
      child: InkWell(
        borderRadius: BorderRadius.circular(tapRadius),
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        child: Container(
          height: itemHeight,
          padding: EdgeInsets.symmetric(
            horizontal: context.rs(14, min: 10, max: 16),
            vertical: context.rs(10, min: 8, max: 12),
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(cardRadius),
            color: isDark ? null : colorScheme.surface,
            gradient: isDark ? AppGradients.cardGradient : LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [
                colorScheme.surface,
                Color.lerp(colorScheme.surface, colorScheme.primary, 0.04)!,
              ],
            ),
            border: Border.all(
              color: isDark ? colorScheme.onSurface.withAlpha(30) : colorScheme.onSurface.withAlpha(15),
            ),
            boxShadow: isDark ? AppShadows.cardShadow : [
              BoxShadow(
                color: Colors.black.withAlpha(18),
                blurRadius: 18,
                spreadRadius: 0,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              // ── Icon with hand-drawn Arc Ring ──
              if (icon != null)
                _buildArcIcon(context, icon!, iconColor),
              SizedBox(width: context.rs(12, min: 8, max: 14)),
              // ── Text ──
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isDark ? AppColors.textPrimary : colorScheme.onSurface,
                        fontSize: context.sp(14, min: 12, max: 16),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: context.rs(2, min: 1, max: 4)),
                    Text(
                      subtitle,
                      maxLines: compact ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: (isDark ? AppColors.textSecondary : colorScheme.onSurface).withAlpha(148),
                        fontSize: context.sp(12, min: 10, max: 14),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: context.rs(10, min: 8, max: 12)),
              // ── Chevron ──
              Container(
                width: context.rs(48, min: 38, max: 54),
                height: context.rs(48, min: 38, max: 54),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: (isDark ? AppColors.textPrimary : colorScheme.onSurface).withAlpha(10),
                ),
                child: Icon(
                  Icons.chevron_left_rounded,
                  color: (isDark ? AppColors.textSecondary : colorScheme.onSurface).withAlpha(150),
                  size: context.rs(28, min: 22, max: 30),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildArcIcon(BuildContext context, IconData iconData, Color color) {
    final iconSize = context.rs(28, min: 24, max: 30);
    final containerSize = context.rs(58, min: 48, max: 64);
    final arcRadius = containerSize / 2 - 2;

    return RepaintBoundary(
      child: SizedBox(
        width: containerSize,
        height: containerSize,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Hand-drawn arc ring
            CustomPaint(
              painter: _HandDrawnArcPainter(
                color: color,
                radius: arcRadius,
              ),
              size: Size(containerSize, containerSize),
            ),
            // Icon — no container, just the icon
            Icon(
              iconData,
              size: iconSize,
              color: color,
            ),
          ],
        ),
      ),
    );
  }
}
