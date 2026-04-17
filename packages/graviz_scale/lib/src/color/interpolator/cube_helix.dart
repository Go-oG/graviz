import 'dart:math';
import 'dart:ui';

import '../color_interpolator.dart';
import '../type.dart';

/// CubeHelix 颜色空间插值器
class CubeHelixInterpolator with ColorInterpolatorMixin implements ColorInterpolator {
  final bool useLong;
  final double gamma;

  const CubeHelixInterpolator({this.useLong = false, this.gamma = 1});

  @override
  Color lerp(List<Color> colors, double t) {
    return piecewiseLerp(colors, t, (aColor, bColor, localT) {
      final a = CubeHelixColor.fromColor(aColor);
      final b = CubeHelixColor.fromColor(bColor);
      final alpha = interpolateAlpha(aColor, bColor, localT);
      final color = CubeHelixColor.lerp(
        a,
        b,
        localT,
        useLong: useLong,
        lightnessT: gamma == 1 ? localT : pow(localT, gamma).toDouble(),
      );
      return color.toColor(alpha: alpha);
    });
  }

  @override
  double invert(List<Color> colors, Color curColor) {
    return invertBySearch(colors, curColor, (t) => lerp(colors, t));
  }
}
