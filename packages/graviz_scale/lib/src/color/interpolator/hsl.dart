import 'package:flutter/painting.dart';

import '../color_interpolator.dart';

/// HSL 颜色空间插值器
class HslInterpolator with ColorInterpolatorMixin implements ColorInterpolator {
  final bool useLong;

  const HslInterpolator({this.useLong = false});

  @override
  Color lerp(List<Color> colors, double t) {
    return piecewiseLerp(colors, t, (aColor, bColor, localT) {
      final a = HSLColor.fromColor(aColor);
      final b = HSLColor.fromColor(bColor);

      final h = _interpolateHue(a, b, localT);
      final s = lerpNumber(a.saturation, b.saturation, localT);
      final l = lerpNumber(a.lightness, b.lightness, localT);
      final alpha = interpolateAlpha(aColor, bColor, localT);

      return HSLColor.fromAHSL(alpha, h, s, l).toColor();
    });
  }

  double _interpolateHue(HSLColor a, HSLColor b, double t) {
    if (a.saturation == 0) {
      return b.hue;
    }
    if (b.saturation == 0) {
      return a.hue;
    }
    return useLong ? lerpHueLong(a.hue, b.hue, t) : lerpHueShort(a.hue, b.hue, t);
  }

  @override
  double invert(List<Color> colors, Color curColor) {
    return invertBySearch(colors, curColor, (t) => lerp(colors, t));
  }
}
