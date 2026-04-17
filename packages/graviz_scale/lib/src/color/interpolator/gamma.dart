import 'dart:math';
import 'dart:ui';

import '../color_interpolator.dart';

/// 带 gamma 校正的 RGB 颜色插值器
class GammaInterpolator with ColorInterpolatorMixin implements ColorInterpolator {
  final double gamma;

  const GammaInterpolator([this.gamma = 1]);

  @override
  Color lerp(List<Color> colors, double t) {
    return piecewiseLerp(colors, t, _lerpPair);
  }

  Color _lerpPair(Color a, Color b, double t) {
    return colorFromARGB(
      alpha: interpolateAlpha(a, b, t),
      red: _interpolateChannel(a.r, b.r, t),
      green: _interpolateChannel(a.g, b.g, t),
      blue: _interpolateChannel(a.b, b.b, t),
    );
  }

  double _interpolateChannel(double a, double b, double t) {
    if (gamma == 1) {
      return lerpNumber(a, b, t);
    }
    final ag = pow(a, gamma).toDouble();
    final bg = pow(b, gamma).toDouble();
    return pow(lerpNumber(ag, bg, t), 1 / gamma).toDouble();
  }

  @override
  double invert(List<Color> colors, Color curColor) {
    return invertBySearch(colors, curColor, (t) => lerp(colors, t));
  }
}
