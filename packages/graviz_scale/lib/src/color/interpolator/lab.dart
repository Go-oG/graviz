import 'dart:ui';

import '../color_interpolator.dart';
import '../type.dart';

/// LAB 颜色空间插值器
class LabInterpolator with ColorInterpolatorMixin implements ColorInterpolator {
  const LabInterpolator();

  @override
  Color lerp(List<Color> colors, double t) {
    return piecewiseLerp(colors, t, (aColor, bColor, localT) {
      final a = LABColor.fromColor(aColor);
      final b = LABColor.fromColor(bColor);
      final alpha = interpolateAlpha(aColor, bColor, localT);
      return LABColor.lerp(a, b, localT).toColor(alpha: alpha);
    });
  }

  @override
  double invert(List<Color> colors, Color curColor) {
    return invertBySearch(colors, curColor, (t) => lerp(colors, t));
  }
}
