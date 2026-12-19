import 'dart:ui';

import '../../utils.dart';
import '../color_interpolator.dart';

/// RGB 线性颜色插值器
class RgbInterpolator with ColorInterpolatorMixin implements ColorInterpolator {
  const RgbInterpolator();

  @override
  Color lerp(List<Color> colors, double t) {
    return piecewiseLerp(colors, t, (a, b, localT) {
      return Color.lerp(a, b, localT)!;
    });
  }

  @override
  double invert(List<Color> colors, Color curColor) {
    normalizeColors(colors);
    if (colors.length == 1) {
      return 0.0;
    }

    var bestT = 0.0;
    var bestD = double.infinity;
    final segmentCount = colors.length - 1;
    for (var i = 0; i < segmentCount; i++) {
      final localT = _invertPair(colors[i], colors[i + 1], curColor);
      final distance = colorDistanceSquared(
        Color.lerp(colors[i], colors[i + 1], localT)!,
        curColor,
      );
      if (distance < bestD) {
        bestD = distance;
        bestT = (i + localT) / segmentCount;
      }
    }
    return bestT;
  }

  double _invertPair(Color startColor, Color endColor, Color curColor) {
    final da = endColor.a - startColor.a;
    final dr = endColor.r - startColor.r;
    final dg = endColor.g - startColor.g;
    final db = endColor.b - startColor.b;
    final denominator = da * da + dr * dr + dg * dg + db * db;
    if (denominator == 0) return 0.0;
    final numerator =
        (curColor.a - startColor.a) * da +
        (curColor.r - startColor.r) * dr +
        (curColor.g - startColor.g) * dg +
        (curColor.b - startColor.b) * db;
    return clampT(numerator / denominator);
  }
}

/// RGB basis 三次 B 样条颜色插值器
class RgbBasicInterpolator
    with ColorInterpolatorMixin
    implements ColorInterpolator {
  const RgbBasicInterpolator();

  bool get _closed => false;

  @override
  Color lerp(List<Color> colors, double t) {
    normalizeColors(colors);
    if (colors.length == 1) return colors.first;
    // 每段只依赖相邻四个颜色，直接读取以支持可变列表。
    final n = colors.length;
    final last = n - 1;
    final scaled = _closed ? wrapT(t) * n : clampT(t) * last;
    if (!_closed && scaled == 0) return colors.first;
    if (!_closed && scaled >= last) return colors.last;
    final i = scaled.floor();
    final f = scaled - i;
    final f2 = f * f, f3 = f2 * f;
    final w0 = 1 - 3 * f + 3 * f2 - f3;
    final w1 = 4 - 6 * f2 + 3 * f3;
    final w2 = 1 + 3 * f + 3 * f2 - 3 * f3;
    final w3 = f3;
    final a = i > 0
        ? colors[i - 1]
        : _closed
        ? colors.last
        : null;
    final b = colors[i];
    final c = colors[(i + 1) % n];
    final d = i + 2 < n
        ? colors[i + 2]
        : _closed
        ? colors[(i + 2) % n]
        : null;
    return colorFromARGB(
      alpha: _basis(w0, w1, w2, w3, a?.a, b.a, c.a, d?.a),
      red: _basis(w0, w1, w2, w3, a?.r, b.r, c.r, d?.r),
      green: _basis(w0, w1, w2, w3, a?.g, b.g, c.g, d?.g),
      blue: _basis(w0, w1, w2, w3, a?.b, b.b, c.b, d?.b),
    );
  }

  static double _basis(
    double w0,
    double w1,
    double w2,
    double w3,
    double? v0,
    double v1,
    double v2,
    double? v3,
  ) =>
      (w0 * (v0 ?? 2 * v1 - v2) +
          w1 * v1 +
          w2 * v2 +
          w3 * (v3 ?? 2 * v2 - v1)) /
      6;

  @override
  double invert(List<Color> colors, Color curColor) =>
      invertBySearch(colors, curColor, (t) => lerp(colors, t));
}

/// 闭合 RGB basis 三次 B 样条颜色插值器
class RgbBasicClosedInterpolator extends RgbBasicInterpolator {
  const RgbBasicClosedInterpolator();

  @override
  bool get _closed => true;
}
