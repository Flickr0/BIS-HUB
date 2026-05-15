import "package:flutter/material.dart";

class Responsive {
  static const double _baseWidth = 390;
  static const double _baseHeight = 844;

  static double width(BuildContext context) => MediaQuery.sizeOf(context).width;

  static double height(BuildContext context) =>
      MediaQuery.sizeOf(context).height;

  static double rs(
    BuildContext context,
    double value, {
    double? min,
    double? max,
  }) {
    var out = value * (width(context) / _baseWidth);
    if (min != null && out < min) out = min;
    if (max != null && out > max) out = max;
    return out;
  }

  static double rh(
    BuildContext context,
    double value, {
    double? min,
    double? max,
  }) {
    var out = value * (height(context) / _baseHeight);
    if (min != null && out < min) out = min;
    if (max != null && out > max) out = max;
    return out;
  }

  static double font(
    BuildContext context,
    double value, {
    double? min,
    double? max,
  }) {
    return rs(context, value, min: min, max: max);
  }
}
