import 'package:flutter/painting.dart';

import '../color_interpolator.dart';

/// HSL 颜色空间插值器
class HslInterpolator extends ColorSpaceInterpolator<HSLColor> {
  final bool useLong;

  const HslInterpolator({this.useLong = false});

  static final _converted = Expando<HSLColor>();

  @override
  HSLColor convert(Color color) =>
      _converted[color] ??= HSLColor.fromColor(color);

  @override
  Color mix(HSLColor a, HSLColor b, double alpha, double t) {
    final h = a.saturation == 0
        ? b.hue
        : b.saturation == 0
        ? a.hue
        : useLong
        ? lerpHueLong(a.hue, b.hue, t)
        : lerpHueShort(a.hue, b.hue, t);
    return HSLColor.fromAHSL(
      alpha,
      h,
      lerpNumber(a.saturation, b.saturation, t),
      lerpNumber(a.lightness, b.lightness, t),
    ).toColor();
  }
}
