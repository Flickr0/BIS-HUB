import 'package:flutter/material.dart';
import 'dart:math' as math;

/// Same geometric patterns from the app background but optimized for card overlay
/// Uses the same design system: hollow rectangles, circles, grids, lines, waves, and wireframes
class ForumGroupDecorator extends CustomPainter {
  final int groupIndex;
  final bool isDark;
  final Color accentColor;

  ForumGroupDecorator({
    required this.groupIndex,
    required this.isDark,
    required this.accentColor,
  });

  // Design specifications (matching main background)
  static const double maxOpacity = 0.15;
  static const double minOpacity = 0.05;

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(groupIndex);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Draw 4-6 decorative elements (fewer than full screen for card overlay)
    const elementCount = 5;
    const elementFunctions = [
      _drawHollowRectangle,
      _drawOutlinedCircle,
      _drawDottedGrid,
      _drawAbstractLine,
      _drawWaveShape,
    ];

    for (int i = 0; i < elementCount; i++) {
      // Random position within card
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height;
      final position = Offset(x, y);

      // Random size
      final sizeMultiplier = 0.02 + random.nextDouble() * 0.06;
      final elementSize = size.width * sizeMultiplier;

      // Random opacity
      final opacity = minOpacity + random.nextDouble() * (maxOpacity - minOpacity);

      // Random rotation
      final rotation = random.nextDouble() * 360;

      // Select random element type
      final elementFn = elementFunctions[random.nextInt(elementFunctions.length)];

      // Random color based on accentColor
      final colors = [accentColor, Color.lerp(accentColor, Colors.white, 0.3)!, Color.lerp(accentColor, Colors.black, 0.2)!];
      final color = colors[random.nextInt(colors.length)];
      paint.color = color.withValues(alpha: opacity);
      paint.strokeWidth = math.max(0.8, size.width * 0.0015);

      // Draw element
      canvas.save();
      canvas.translate(position.dx, position.dy);
      canvas.rotate(rotation * math.pi / 180);
      elementFn(canvas, paint, random, Offset.zero, elementSize, opacity);
      canvas.restore();
    }
  }

  /// Hollow rectangle with 3D outline style
  static void _drawHollowRectangle(
    Canvas canvas,
    Paint paint,
    math.Random random,
    Offset position,
    double size,
    double opacity,
  ) {
    final rect = Rect.fromCenter(
      center: position,
      width: size,
      height: size * (0.7 + random.nextDouble() * 0.6),
    );
    canvas.drawRect(rect, paint);

    final innerRect = rect.deflate(size * 0.15);
    paint.strokeWidth *= 0.6;
    canvas.drawRect(innerRect, paint);
  }

  /// Small outlined circles
  static void _drawOutlinedCircle(
    Canvas canvas,
    Paint paint,
    math.Random random,
    Offset position,
    double size,
    double opacity,
  ) {
    canvas.drawCircle(position, size * 0.5, paint);
    paint.strokeWidth *= 0.5;
    canvas.drawCircle(position, size * 0.3, paint);
  }

  /// Tiny dotted grid
  static void _drawDottedGrid(
    Canvas canvas,
    Paint paint,
    math.Random random,
    Offset position,
    double size,
    double opacity,
  ) {
    final gridSize = random.nextBool() ? 3 : 4;
    final dotRadius = size * 0.08;
    final spacing = size / (gridSize + 1);

    paint.style = PaintingStyle.fill;
    for (int i = 0; i < gridSize; i++) {
      for (int j = 0; j < gridSize; j++) {
        final x = position.dx - size / 2 + spacing * (i + 1);
        final y = position.dy - size / 2 + spacing * (j + 1);
        canvas.drawCircle(Offset(x, y), dotRadius, paint);
      }
    }
    paint.style = PaintingStyle.stroke;
  }

  /// Short abstract lines
  static void _drawAbstractLine(
    Canvas canvas,
    Paint paint,
    math.Random random,
    Offset position,
    double size,
    double opacity,
  ) {
    final startX = position.dx - size * 0.3;
    final endX = position.dx + size * 0.3;
    final startY = position.dy;
    final endY = position.dy;

    canvas.drawLine(
      Offset(startX, startY),
      Offset(endX, endY),
      paint,
    );

    final accentLength = size * 0.15;
    canvas.drawLine(
      Offset(startX, startY - accentLength),
      Offset(startX, startY + accentLength),
      paint,
    );
    canvas.drawLine(
      Offset(endX, endY - accentLength),
      Offset(endX, endY + accentLength),
      paint,
    );
  }

  /// Small wave shapes
  static void _drawWaveShape(
    Canvas canvas,
    Paint paint,
    math.Random random,
    Offset position,
    double size,
    double opacity,
  ) {
    final path = Path();
    final width = size;
    final height = size * 0.4;

    path.moveTo(position.dx - width / 2, position.dy);
    for (int i = 0; i <= 4; i++) {
      final x = position.dx - width / 2 + (width / 4) * i;
      final y = position.dy + (i.isEven ? height : -height);
      if (i == 0) {
        path.moveTo(x, position.dy);
      } else {
        path.quadraticBezierTo(
          x - width / 8,
          y,
          x,
          position.dy,
        );
      }
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(ForumGroupDecorator oldDelegate) {
    return oldDelegate.groupIndex != groupIndex ||
        oldDelegate.isDark != isDark ||
        oldDelegate.accentColor != accentColor;
  }
}
