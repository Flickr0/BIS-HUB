import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'dart:math' as math;

/// Premium geometric decorator painter inspired by the BIS Al-Azhar website background
/// Features isometric blocks, dotted grids, wavy lines, and subtle abstract symbols
class GeometricPatternsPainter extends CustomPainter {
  final Size screenSize;
  final int seed;
  final ColorScheme colorScheme;
  
  // Design specifications for high-end subtle background
  static const double maxOpacity = 0.18; 
  static const double minOpacity = 0.06;
  
  // Configuration
  static const int elementCount = 32; 

  GeometricPatternsPainter({
    required this.screenSize,
    required this.colorScheme,
    this.seed = 42,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(seed);
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    _drawDecorativeElements(
      canvas,
      paint,
      random,
    );
  }

  void _drawDecorativeElements(
    Canvas canvas,
    Paint paint,
    math.Random random,
  ) {
    const elementFunctions = [
      _drawIsometricBlock,
      _drawDottedGrid,
      _drawWavyLine,
      _drawTickLine,
      _drawCross,
      _drawHollowCircle,
      _drawDoubleSquare,
    ];

    int elementsPlaced = 0;

    // Targeted distribution in corners and edges to match reference website layout
    final zones = [
      Rect.fromLTWH(0, 0, screenSize.width * 0.45, screenSize.height * 0.4), // TL
      Rect.fromLTWH(screenSize.width * 0.55, 0, screenSize.width * 0.45, screenSize.height * 0.4), // TR
      Rect.fromLTWH(0, screenSize.height * 0.6, screenSize.width * 0.45, screenSize.height * 0.4), // BL
      Rect.fromLTWH(screenSize.width * 0.55, screenSize.height * 0.6, screenSize.width * 0.45, screenSize.height * 0.4), // BR
      Rect.fromLTWH(screenSize.width * 0.1, screenSize.height * 0.4, screenSize.width * 0.8, screenSize.height * 0.2), // Edges
    ];

    for (final zone in zones) {
      final count = random.nextInt(3) + 3;
      elementsPlaced += _placeElementsInZone(
        canvas,
        paint,
        random,
        zone,
        elementFunctions,
        count,
      );
    }

    // Sparsely fill any remaining to reach target count
    if (elementsPlaced < elementCount) {
      _placeElementsInZone(
        canvas,
        paint,
        random,
        Rect.fromLTWH(0, 0, screenSize.width, screenSize.height),
        elementFunctions,
        elementCount - elementsPlaced,
      );
    }
  }

  int _placeElementsInZone(
    Canvas canvas,
    Paint paint,
    math.Random random,
    Rect zone,
    List<void Function(Canvas, Paint, math.Random, Offset, double)> elementFunctions,
    int count,
  ) {
    for (int i = 0; i < count; i++) {
      final x = zone.left + random.nextDouble() * zone.width;
      final y = zone.top + random.nextDouble() * zone.height;
      
      final sizeMultiplier = 0.04 + random.nextDouble() * 0.08;
      final elementSize = screenSize.width * sizeMultiplier;
      final opacity = minOpacity + random.nextDouble() * (maxOpacity - minOpacity);
      
      // Select color based on reference: Mix of primary blue and a gold-yellow accent
      final isGold = random.nextDouble() > 0.75;
      final isDark = colorScheme.brightness == Brightness.dark;
      
      final color = isGold 
          ? const Color(0xFFC89A2B) // BIS Gold accent
          : (isDark ? colorScheme.primaryContainer : colorScheme.primary);
      
      paint.color = color.withOpacity(opacity);
      paint.strokeWidth = math.max(1.2, screenSize.width * (isDark ? 0.003 : 0.0025));

      canvas.save();
      canvas.translate(x, y);
      
      // Different shapes need different base rotations
      final rotation = random.nextDouble() * 2 * math.pi;
      canvas.rotate(rotation);
      
      final fn = elementFunctions[random.nextInt(elementFunctions.length)];
      fn(canvas, paint, random, Offset.zero, elementSize);
      
      canvas.restore();
    }
    return count;
  }

  // --- Specialized Shape Drawing Functions ---

  static void _drawIsometricBlock(Canvas canvas, Paint paint, math.Random random, Offset pos, double size) {
    final w = size * 0.8;
    final h = size * 0.4;
    final depth = size * 0.2;
    
    final path = Path()
      ..moveTo(pos.dx - w/2, pos.dy)
      ..lineTo(pos.dx, pos.dy - h/2)
      ..lineTo(pos.dx + w/2, pos.dy)
      ..lineTo(pos.dx, pos.dy + h/2)
      ..close()
      // Top face connection
      ..moveTo(pos.dx - w/2, pos.dy)
      ..lineTo(pos.dx - w/2, pos.dy + depth)
      ..lineTo(pos.dx, pos.dy + h/2 + depth)
      ..lineTo(pos.dx + w/2, pos.dy + depth)
      ..lineTo(pos.dx + w/2, pos.dy)
      ..moveTo(pos.dx, pos.dy + h/2)
      ..lineTo(pos.dx, pos.dy + h/2 + depth);
      
    canvas.drawPath(path, paint);
  }

  static void _drawDottedGrid(Canvas canvas, Paint paint, math.Random random, Offset pos, double size) {
    final prevStyle = paint.style;
    paint.style = PaintingStyle.fill;
    final dots = random.nextBool() ? 3 : 4;
    final spacing = size / (dots + 1);
    for (int i = 0; i < dots; i++) {
      for (int j = 0; j < dots; j++) {
        canvas.drawCircle(
          Offset(pos.dx - size/2 + spacing*(i+1), pos.dy - size/2 + spacing*(j+1)),
          size * 0.03,
          paint,
        );
      }
    }
    paint.style = prevStyle;
  }

  static void _drawWavyLine(Canvas canvas, Paint paint, math.Random random, Offset pos, double size) {
    final path = Path();
    final steps = 4;
    final stepW = size / steps;
    final amp = size * 0.15;
    
    path.moveTo(pos.dx - size/2, pos.dy);
    for (int i = 1; i <= steps; i++) {
      final x = pos.dx - size/2 + i * stepW;
      final y = pos.dy + (i.isEven ? amp : -amp);
      path.quadraticBezierTo(x - stepW/2, y, x, pos.dy);
    }
    canvas.drawPath(path, paint);
  }

  static void _drawTickLine(Canvas canvas, Paint paint, math.Random random, Offset pos, double size) {
    final len = size * 0.7;
    final tick = size * 0.1;
    canvas.drawLine(Offset(pos.dx - len/2, pos.dy), Offset(pos.dx + len/2, pos.dy), paint);
    canvas.drawLine(Offset(pos.dx - len/2, pos.dy - tick), Offset(pos.dx - len/2, pos.dy + tick), paint);
    canvas.drawLine(Offset(pos.dx + len/2, pos.dy - tick), Offset(pos.dx + len/2, pos.dy + tick), paint);
  }

  static void _drawCross(Canvas canvas, Paint paint, math.Random random, Offset pos, double size) {
    final len = size * 0.25;
    canvas.drawLine(Offset(pos.dx - len, pos.dy), Offset(pos.dx + len, pos.dy), paint);
    canvas.drawLine(Offset(pos.dx, pos.dy - len), Offset(pos.dx, pos.dy + len), paint);
  }

  static void _drawHollowCircle(Canvas canvas, Paint paint, math.Random random, Offset pos, double size) {
    canvas.drawCircle(pos, size * 0.35, paint);
    if (random.nextBool()) {
      canvas.drawCircle(pos, size * 0.05, paint..style = PaintingStyle.fill);
      paint.style = PaintingStyle.stroke;
    }
  }

  static void _drawDoubleSquare(Canvas canvas, Paint paint, math.Random random, Offset pos, double size) {
    final s = size * 0.5;
    canvas.drawRect(Rect.fromCenter(center: pos, width: s, height: s), paint);
    canvas.drawRect(Rect.fromCenter(center: Offset(pos.dx + s*0.2, pos.dy + s*0.2), width: s, height: s), paint);
  }

  @override
  bool shouldRepaint(covariant GeometricPatternsPainter oldDelegate) {
    return oldDelegate.screenSize != screenSize || oldDelegate.colorScheme != colorScheme;
  }
}
