import 'dart:math';
import 'dart:ui';

import '../color_interpolator.dart';

/// 带 gamma 校正的 RGB 颜色插值器
class GammaInterpolator
    extends ColorSpaceInterpolator<(double, double, double)> {
  final double gamma;

  final double _inverse;
  const GammaInterpolator([this.gamma = 1])
    : assert(
        gamma > 0 && gamma < double.infinity,
        'gamma must be positive and finite',
      ),
      _inverse = 1 / gamma;

  static final _converted =
      Expando<({double gamma, (double, double, double) channels})>();

  @override
  (double, double, double) convert(Color color) {
    if (gamma == 1) return (color.r, color.g, color.b);
    if (!gamma.isFinite || gamma <= 0) {
      throw ArgumentError.value(
        gamma,
        'gamma',
        'Expected a positive finite gamma',
      );
    }
    final cached = _converted[color];
    if (cached != null && cached.gamma == gamma) return cached.channels;
    final channels = (
      pow(color.r, gamma).toDouble(),
      pow(color.g, gamma).toDouble(),
      pow(color.b, gamma).toDouble(),
    );
    _converted[color] = (gamma: gamma, channels: channels);
    return channels;
  }

  @override
  Color mix(
    (double, double, double) a,
    (double, double, double) b,
    double alpha,
    double t,
  ) {
    return colorFromARGB(
      alpha: alpha,
      red: _channel(a.$1, b.$1, t),
      green: _channel(a.$2, b.$2, t),
      blue: _channel(a.$3, b.$3, t),
    );
  }

  double _channel(double a, double b, double t) {
    final value = lerpNumber(a, b, t);
    return gamma == 1 ? value : pow(value, _inverse).toDouble();
  }
}
