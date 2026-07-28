import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'dart:ui' as ui;

/// Lightweight in-app avatar cropper.
/// Pure Dart — no native dependencies, no APK bloat.
/// Returns the cropped 512×512 PNG bytes, or null if cancelled.
class AvatarCropperScreen extends StatefulWidget {
  const AvatarCropperScreen({super.key, required this.imageBytes});

  /// Raw image bytes (PNG, JPEG, etc.)
  final Uint8List imageBytes;

  /// Push this route and get back `Uint8List?` (cropped 512×512 PNG)
  static Future<Uint8List?> crop(
    BuildContext context, {
    required Uint8List imageBytes,
  }) {
    return Navigator.of(context).push<Uint8List>(
      MaterialPageRoute(
        builder: (_) => AvatarCropperScreen(imageBytes: imageBytes),
        fullscreenDialog: true,
      ),
    );
  }

  @override
  State<AvatarCropperScreen> createState() => _AvatarCropperScreenState();
}

class _AvatarCropperScreenState extends State<AvatarCropperScreen> {
  final TransformationController _transformCtrl = TransformationController();
  ui.Image? _image;
  Size _imageSize = Size.zero;
  bool _loading = true;
  String? _error;
  bool _initialTransformSet = false;
  double _screenCropSize = 256.0;
  double _cropLeft = 0.0;
  double _cropTop = 0.0;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void dispose() {
    _transformCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadImage() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.imageBytes);
      final frame = await codec.getNextFrame();
      if (!mounted) return;
      setState(() {
        _image = frame.image;
        _imageSize = Size(_image!.width.toDouble(), _image!.height.toDouble());
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  double _cropSizeForConstraints(BoxConstraints constraints) {
    return math.min(
      math.min(constraints.maxWidth, constraints.maxHeight) * 0.75,
      math.min(constraints.maxWidth, constraints.maxHeight) - 40,
    );
  }
  Future<Uint8List?> _doCrop() async {
    final image = _image;
    if (image == null) return null;

    final matrix = _transformCtrl.value;
    const outputSize = 512.0;
    final circleSize = _screenCropSize;

    final inv = Matrix4.tryInvert(matrix);
    if (inv == null) return null;

    // Center of the crop circle in screen coordinates
    final cx = _cropLeft + circleSize / 2;
    final cy = _cropTop + circleSize / 2;
    final centerOnScreen = Offset(cx, cy);

    // Map circle center and right-edge point to image coordinates
    final centerInImage = MatrixUtils.transformPoint(inv, centerOnScreen);
    final rightEdgeInImage = MatrixUtils.transformPoint(
      inv,
      Offset(cx + circleSize / 2, cy),
    );
    final radiusInImage = (rightEdgeInImage - centerInImage).distance;

    final srcLeft = centerInImage.dx - radiusInImage;
    final srcTop = centerInImage.dy - radiusInImage;
    final srcSide = radiusInImage * 2;

    if (srcSide <= 0 || srcLeft.isNaN || srcTop.isNaN) return null;

    // Clamp to image bounds
    final clampedLeft = math.max(0.0, srcLeft);
    final clampedTop = math.max(0.0, srcTop);
    final clampedRight = math.min(image.width.toDouble(), srcLeft + srcSide);
    final clampedBottom = math.min(image.height.toDouble(), srcTop + srcSide);
    final clampedWidth = clampedRight - clampedLeft;
    final clampedHeight = clampedBottom - clampedTop;
    if (clampedWidth <= 0 || clampedHeight <= 0) return null;

    // Scale to fit 512×512 output
    final scale = outputSize / math.max(clampedWidth, clampedHeight);
    final dstW = (clampedWidth * scale).round();
    final dstH = (clampedHeight * scale).round();

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, outputSize, outputSize));

    canvas.clipRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, outputSize, outputSize),
        Radius.circular(outputSize / 2),
      ),
    );

    canvas.drawColor(Colors.white, BlendMode.src);

    final dx = (outputSize - dstW) / 2;
    final dy = (outputSize - dstH) / 2;

    final srcRect = Rect.fromLTWH(clampedLeft, clampedTop, clampedWidth, clampedHeight);
    final dstRect = Rect.fromLTWH(dx, dy, dstW.toDouble(), dstH.toDouble());

    canvas.drawImageRect(image, srcRect, dstRect, Paint()..filterQuality = FilterQuality.high);

    final picture = recorder.endRecording();
    final img = await picture.toImage(outputSize.round(), outputSize.round());
    final pngBytes = await img.toByteData(format: ui.ImageByteFormat.png);
    return pngBytes?.buffer.asUint8List();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('اقتصاص الصورة'),
        actions: [
          TextButton(
            onPressed: _loading ? null : () async {
              final result = await _doCrop();
              if (!mounted) return;
              if (result != null) {
                Navigator.of(context).pop(result);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('فشل الاقتصاص، حاول مرة أخرى')),
                );
              }
            },
            child: const Text(
              'تأكيد',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : _error != null
              ? Center(
                  child: Text(
                    'خطأ: $_error',
                    style: const TextStyle(color: Colors.white70),
                  ),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    return _buildCropper(constraints);
                  },
                ),
    );
  }

  Widget _buildCropper(BoxConstraints constraints) {
    if (_image == null) return const SizedBox.shrink();

    final cropSize = _cropSizeForConstraints(constraints);
    final screenW = constraints.maxWidth;
    final screenH = constraints.maxHeight;
    _screenCropSize = cropSize;
    _cropLeft = (screenW - cropSize) / 2;
    _cropTop = (screenH - cropSize) / 2;

    // Set initial transform once
    if (!_initialTransformSet && !_loading) {
      final fitScale = math.min(
        cropSize / _imageSize.width,
        cropSize / _imageSize.height,
      ) * 0.85;

      final matrix = Matrix4.identity()
        ..translate(screenW / 2, screenH / 2)
        ..scale(fitScale)
        ..translate(-_imageSize.width / 2, -_imageSize.height / 2);

      // Post-frame so the widget tree is ready
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _transformCtrl.value = matrix;
        }
      });
      _initialTransformSet = true;
    }

    return SizedBox(
      width: screenW,
      height: screenH,
      child: Stack(
        children: [
          // The image — full screen, zoomable and pannable
          Positioned.fill(
            child: InteractiveViewer(
              transformationController: _transformCtrl,
              boundaryMargin: EdgeInsets.all(cropSize * 2),
              minScale: 0.08,
              maxScale: 6.0,
              constrained: false,
              child: SizedBox(
                width: _imageSize.width,
                height: _imageSize.height,
                child: RawImage(
                  image: _image!,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ),
          ),

          // Dark overlay with circular cutout
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _CircleOverlayPainter(
                  cropCenter: Offset(_cropLeft + cropSize / 2, _cropTop + cropSize / 2),
                  cropRadius: cropSize / 2,
                ),
              ),
            ),
          ),

          // Grid lines inside the crop circle (no pointer interaction)
          Positioned(
            left: _cropLeft,
            top: _cropTop,
            child: IgnorePointer(
              child: SizedBox(
                width: cropSize,
                height: cropSize,
                child: CustomPaint(
                  painter: _GridPainter(),
                ),
              ),
            ),
          ),

          // Top instruction
          Positioned(
            top: 12,
            left: 0,
            right: 0,
            child: Center(
              child: Text(
                'حرّك الصورة وكبّرها لتحديد المنطقة المطلوبة',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Draws a semi-transparent dark overlay with a circular cutout.
class _CircleOverlayPainter extends CustomPainter {
  _CircleOverlayPainter({
    required this.cropCenter,
    required this.cropRadius,
  });

  final Offset cropCenter;
  final double cropRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final overlay = Paint()
      ..color = Colors.black.withAlpha(190)
      ..style = PaintingStyle.fill;

    final path = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addOval(Rect.fromCircle(center: cropCenter, radius: cropRadius));

    canvas.drawPath(
      Path.combine(PathOperation.reverseDifference, path, Path()),
      overlay,
    );
  }

  @override
  bool shouldRepaint(covariant _CircleOverlayPainter oldDelegate) {
    return oldDelegate.cropCenter != cropCenter || oldDelegate.cropRadius != cropRadius;
  }
}

/// Thin grid lines (Rule of Thirds) inside the crop area.
class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withAlpha(50)
      ..strokeWidth = 0.5;

    for (var i = 1; i <= 2; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    for (var i = 1; i <= 2; i++) {
      final x = size.width * i / 3;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    final borderPaint = Paint()
      ..color = Colors.white.withAlpha(200)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(Offset(size.width / 2, size.height / 2), size.width / 2, borderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
