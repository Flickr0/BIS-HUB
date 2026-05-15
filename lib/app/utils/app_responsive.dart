import "package:flutter/material.dart";

class AppResponsive {
  static const double _referenceWidth = 390;
  static const double _minScale = 0.82;
  static const double _maxScale = 1.00;

  static double scaleOf(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final raw = width / _referenceWidth;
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
    var out = value * scaleOf(context);
    if (min != null && out < min) out = min;
    if (max != null && out > max) out = max;
    return out;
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
    final effective = systemScale.clamp(0.9, 1.08);
    return TextScaler.linear(effective);
  }

  static double globalScaleForWidth(double width) {
    return 1.0;
  }

  static Widget wrapAppWithGlobalScale({
    required MediaQueryData mediaQuery,
    required Widget child,
  }) {
    return child;
  }
}

extension AppResponsiveContext on BuildContext {
  double rs(double value, {double? min, double? max}) {
    return AppResponsive.size(this, value, min: min, max: max);
  }
}
