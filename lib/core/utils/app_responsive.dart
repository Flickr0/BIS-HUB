import "package:flutter/foundation.dart";
import "package:flutter/material.dart";

class AppResponsive {
  static const double _referenceWidth = 390;
  static const double _minScale = 0.82;
  static double get _maxScale => 1.00;
  static const double maxWebPhoneWidth = 600;

  static const double maxPhoneContentWidth = 430;
  static const double maxTabletContentWidth = 540;

  static double scaleOf(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final shortestSide = MediaQuery.sizeOf(context).shortestSide;
    
    if (kIsWeb) {
      if (width > 600) return 0.82;
      final raw = width / _referenceWidth;
      return raw.clamp(_minScale, 1.0).toDouble();
    }

    final raw = width / _referenceWidth;

    // Mobile phones (shortestSide < 600): cap at the 360px reference scale
    // so all phones share the same visual density as the current Android 360px baseline.
    // A 360px phone: raw = 360/390 ≈ 0.923 → produces rs(70) = 64.6
    // An iPhone (402px): raw = 402/390 ≈ 1.03 → capped at 0.923 → rs(70) = 64.6
    if (shortestSide < 600) {
      const double phoneMaxScale = 360.0 / _referenceWidth; // 0.9230769...
      return raw.clamp(_minScale, phoneMaxScale).toDouble();
    }

    return raw.clamp(_minScale, _maxScale).toDouble();
  }

  static double scaleForWidth(double width) {
    final raw = width / _referenceWidth;

    return raw.clamp(_minScale, _maxScale).toDouble();
  }

  static double size(
    BuildContext context,
    double value, {
    double? min,
    double? max,
  }) {
    double out = value * scaleOf(context);

    if (min != null && out < min) {
      out = min;
    }

    if (max != null && out > max) {
      out = max;
    }

    return out;
  }

  static double font(
    BuildContext context,
    double value, {
    double? min,
    double? max,
  }) {
    var ss = MediaQuery.sizeOf(context).shortestSide;

    // Mobile phones (shortestSide < 600): cap shortestSide at 360
    // so all phones share the same font density as Android 360px baseline.
    // Android 360px → deviceScale = 0.86, produces sp(16) = 13.76
    // iPhone 402px → was 0.92 (produces sp(16) = 14.72), now also 0.86
    if (!kIsWeb && ss < 600) {
      ss = ss.clamp(0, 360);
    }

    final deviceScale = kIsWeb
        ? (ss <= 320
            ? 0.88
            : ss <= 360
                ? 0.92
                : ss <= 390
                    ? 0.96
                    : 1.0)
        : (ss <= 320
            ? 0.82
            : ss <= 360
                ? 0.86
                : ss <= 390
                    ? 0.90
                    : 0.92);

    double out = value * deviceScale;

    if (min != null && out < min) {
      out = min;
    }

    if (max != null && out > max) {
      out = max;
    }

    return out;
  }

  static double rs(
    BuildContext context,
    double value, {
    double? min,
    double? max,
  }) {
    return size(context, value, min: min, max: max);
  }

  static double sp(
    BuildContext context,
    double value, {
    double? min,
    double? max,
  }) {
    return font(context, value, min: min, max: max);
  }

  static double horizontalPagePadding(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;

    if (kIsWeb) {
      // على الويب، نزيد الحواف الجانبية كلما زاد عرض الشاشة للحفاظ على المحتوى في المنتصف بشكل أنيق
      if (width > 800) return (width - 720) / 2;
      if (width > 500) return (width - 480) / 2;
      return 16.0; // للموبايلات في المتصفح
    }

    final shortestSide = MediaQuery.sizeOf(context).shortestSide;
    final maxContentWidth = shortestSide >= 600
        ? maxTabletContentWidth
        : maxPhoneContentWidth;

    final innerPadding = size(context, 18, min: 12, max: 18);
    final outerPadding = ((width - maxContentWidth) / 2)
        .clamp(0.0, double.infinity)
        .toDouble();

    return outerPadding + innerPadding;
  }

  static EdgeInsets pageInsets(
    BuildContext context, {
    double top = 0,
    double bottom = 0,
  }) {
    final horizontal = horizontalPagePadding(context);

    return EdgeInsets.fromLTRB(
      horizontal,
      size(context, top, min: top * 0.75, max: top),
      horizontal,
      size(context, bottom, min: bottom * 0.75, max: bottom),
    );
  }

  static EdgeInsets scaleInsets(BuildContext context, EdgeInsets insets) {
    return EdgeInsets.fromLTRB(
      size(context, insets.left),
      size(context, insets.top),
      size(context, insets.right),
      size(context, insets.bottom),
    );
  }

  static TextScaler adaptiveTextScaler(MediaQueryData data) {
    final systemScale = data.textScaler.scale(1.0);

    if (kIsWeb) {
      return TextScaler.linear((systemScale * 0.92).clamp(0.8, 1.15));
    }

    return TextScaler.linear(systemScale);
  }

  static double globalScaleForWidth(double width) {
    if (width <= 320) return 0.88;
    if (width <= 360) return 0.94;
    return 1.0;
  }

  static bool shouldBlockWebLargeScreen(MediaQueryData mediaQuery) {
    if (!kIsWeb) return false;

    return mediaQuery.size.width > maxWebPhoneWidth;
  }

  static Widget webMobileOnlyWarning(MediaQueryData mediaQuery) {
    final textScaler = adaptiveTextScaler(mediaQuery);

    return MediaQuery(
      data: mediaQuery.copyWith(textScaler: textScaler),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Builder(
          builder: (context) {
            final cs = Theme.of(context).colorScheme;
            return Scaffold(
              backgroundColor: cs.surface,
              body: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: cs.primary.withAlpha(25),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.phone_android_rounded,
                              color: cs.primary,
                              size: 34,
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            "افتح التطبيق من الموبايل",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: cs.onSurface,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            "نسخة الويب متاحة لشاشات الموبايل فقط. من فضلك افتح الرابط من هاتفك لاستخدام التطبيق.",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: cs.onSurface.withAlpha(180),
                              fontSize: 15,
                              height: 1.55,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  static Widget wrapAppWithGlobalScale({
    required MediaQueryData mediaQuery,
    required Widget child,
    Color? backgroundColor,
  }) {
    if (!kIsWeb) return child;

    final screenSize = mediaQuery.size;
    // على الويب، نجعل التطبيق يأخذ العرض الكامل للمتصفح مع الحفاظ على مقاييس النصوص
    final constrainedMediaQuery = mediaQuery.copyWith(
      size: screenSize,
      textScaler: adaptiveTextScaler(mediaQuery),
    );

    return MediaQuery(
      data: constrainedMediaQuery,
      child: child,
    );
  }
}

class Responsive {
  static double rs(
    BuildContext context,
    double value, {
    double? min,
    double? max,
  }) {
    return AppResponsive.rs(context, value, min: min, max: max);
  }

  static double sp(
    BuildContext context,
    double value, {
    double? min,
    double? max,
  }) {
    return AppResponsive.sp(context, value, min: min, max: max);
  }
}

extension AppResponsiveContext on BuildContext {
  double rs(double value, {double? min, double? max}) {
    return AppResponsive.rs(this, value, min: min, max: max);
  }

  double sp(double value, {double? min, double? max}) {
    return AppResponsive.sp(this, value, min: min, max: max);
  }

  double get shortestSide {
    return MediaQuery.sizeOf(this).shortestSide;
  }
}
