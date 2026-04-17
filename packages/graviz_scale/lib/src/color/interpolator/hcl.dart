import 'dart:ui';

import '../color_interpolator.dart';
import '../type.dart';

/// HCL 颜色空间插值器
class HclInterpolator with ColorInterpolatorMixin implements ColorInterpolator {
  final bool useLong;

  const HclInterpolator({this.useLong = false});

  @override
  Color lerp(List<Color> colors, double t) {
    return piecewiseLerp(colors, t, (aColor, bColor, localT) {
      final a = HClColor.fromColor(aColor);
      final b = HClColor.fromColor(bColor);
      final alpha = interpolateAlpha(aColor, bColor, localT);
      final color = useLong ? HClColor.lerpLong(a, b, localT) : HClColor.lerp(a, b, localT);
      return color.toColor(alpha: alpha);
    });
  }

  @override
  double invert(List<Color> colors, Color curColor) {
    return invertBySearch(colors, curColor, (t) => lerp(colors, t));
  }
}
