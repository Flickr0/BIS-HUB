import "package:flutter/material.dart";

class AppResponsive {
  static const double _referenceWidth = 390;
  static const double _minScale = 0.82;
  static const double _maxScale = 1.00;

  static const double maxPhoneContentWidth = 430;
  static const double maxTabletContentWidth = 540;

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
    final shortestSide = MediaQuery.sizeOf(context).shortestSide;

    final deviceScale = shortestSide <= 320
        ? 0.88
        : shortestSide <= 360
        ? 0.92
        : shortestSide <= 390
        ? 0.96
        : 1.0;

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
    return size(
      context,
      value,
      min: min,
      max: max,
    );
  }

  static double sp(
      BuildContext context,
      double value, {
        double? min,
        double? max,
      }) {
    return font(
      context,
      value,
      min: min,
      max: max,
    );
  }

  static double horizontalPagePadding(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;

    final shortestSide = MediaQuery.sizeOf(context).shortestSide;

    final maxContentWidth = shortestSide >= 600
        ? maxTabletContentWidth
        : maxPhoneContentWidth;

    final innerPadding = size(
      context,
      18,
      min: 12,
      max: 18,
    );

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

  static EdgeInsets scaleInsets(
      BuildContext context,
      EdgeInsets insets,
      ) {
    return EdgeInsets.fromLTRB(
      size(context, insets.left),
      size(context, insets.top),
      size(context, insets.right),
      size(context, insets.bottom),
    );
  }

  static TextScaler adaptiveTextScaler(
      MediaQueryData data,
      ) {
    final systemScale = data.textScaler.scale(1.0);

    final effective = systemScale.clamp(0.85, 1.3);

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

class Responsive {
  static double rs(
      BuildContext context,
      double value, {
        double? min,
        double? max,
      }) {
    return AppResponsive.rs(
      context,
      value,
      min: min,
      max: max,
    );
  }

  static double sp(
      BuildContext context,
      double value, {
        double? min,
        double? max,
      }) {
    return AppResponsive.sp(
      context,
      value,
      min: min,
      max: max,
    );
  }
}

extension AppResponsiveContext on BuildContext {
  double rs(
      double value, {
        double? min,
        double? max,
      }) {
    return AppResponsive.rs(
      this,
      value,
      min: min,
      max: max,
    );
  }

  double sp(
      double value, {
        double? min,
        double? max,
      }) {
    return AppResponsive.sp(
      this,
      value,
      min: min,
      max: max,
    );
  }

  double get shortestSide {
    return MediaQuery.sizeOf(this).shortestSide;
  }
}