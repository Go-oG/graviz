import 'dart:ui';

import '../../utils.dart';
import '../color_interpolator.dart';

///按颜色列表实例缓存通道值
///
///色标的 range 与调色板在构建后视为不可变，因此可以安全地按实例复用；
///缓存设上限，避免长期持有大量临时颜色列表。
final Map<List<Color>, _RgbChannels> _channelCache = Map<List<Color>, _RgbChannels>.identity();

_RgbChannels _channelsOf(List<Color> colors) {
  final cached = _channelCache[colors];
  if (cached != null && cached.length == colors.length) {
    return cached;
  }
  if (_channelCache.length >= 128) {
    _channelCache.clear();
  }
  final channels = _RgbChannels.of(colors);
  _channelCache[colors] = channels;
  return channels;
}

///预提取的 RGBA 通道数组
final class _RgbChannels {
  final List<double> red;
  final List<double> green;
  final List<double> blue;
  final List<double> alpha;

  _RgbChannels._(this.red, this.green, this.blue, this.alpha);

  factory _RgbChannels.of(List<Color> colors) {
    final count = colors.length;
    final red = List<double>.filled(count, 0);
    final green = List<double>.filled(count, 0);
    final blue = List<double>.filled(count, 0);
    final alpha = List<double>.filled(count, 0);
    for (var i = 0; i < count; i++) {
      final color = colors[i];
      red[i] = color.r;
      green[i] = color.g;
      blue[i] = color.b;
      alpha[i] = color.a;
    }
    return _RgbChannels._(red, green, blue, alpha);
  }

  int get length => red.length;
}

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
      final candidateT = (i + localT) / segmentCount;
      final distance = colorDistanceSquared(lerp(colors, candidateT), curColor);
      if (distance < bestD) {
        bestD = distance;
        bestT = candidateT;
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
class RgbBasicInterpolator with ColorInterpolatorMixin implements ColorInterpolator {
  const RgbBasicInterpolator();

  @override
  Color lerp(List<Color> colors, double t) {
    normalizeColors(colors);
    if (colors.length == 1) return colors.first;

    final channels = _channelsOf(colors);
    final normalizedT = clampT(t);
    return colorFromARGB(
      alpha: _basis(channels.alpha, normalizedT),
      red: _basis(channels.red, normalizedT),
      green: _basis(channels.green, normalizedT),
      blue: _basis(channels.blue, normalizedT),
    );
  }

  /// 计算单个通道的 basis 样条值
  double _basis(List<double> values, double t) {
    final n = values.length - 1;
    if (n == 0) return values[0];

    final i = t >= 1 ? n - 1 : (t <= 0 ? 0 : (t * n).floor());
    final v1 = values[i];
    final v2 = values[i + 1];
    final v0 = i > 0 ? values[i - 1] : 2 * v1 - v2;
    final v3 = i < n - 1 ? values[i + 2] : 2 * v2 - v1;

    final f = (t - i / n) * n;
    return _basisValue(f, v0, v1, v2, v3);
  }

  double _basisValue(double f, double v0, double v1, double v2, double v3) {
    final f2 = f * f;
    final f3 = f2 * f;

    return clampUnit(
      ((1 - 3 * f + 3 * f2 - f3) * v0 + (4 - 6 * f2 + 3 * f3) * v1 + (1 + 3 * f + 3 * f2 - 3 * f3) * v2 + f3 * v3) / 6,
    );
  }

  @override
  double invert(List<Color> colors, Color curColor) {
    return invertBySearch(colors, curColor, (t) => lerp(colors, t));
  }
}

/// 闭合 RGB basis 三次 B 样条颜色插值器
class RgbBasicClosedInterpolator with ColorInterpolatorMixin implements ColorInterpolator {
  const RgbBasicClosedInterpolator();

  @override
  Color lerp(List<Color> colors, double t) {
    normalizeColors(colors);
    if (colors.length == 1) return colors.first;

    final channels = _channelsOf(colors);
    return colorFromARGB(
      alpha: _basisClosed(channels.alpha, t),
      red: _basisClosed(channels.red, t),
      green: _basisClosed(channels.green, t),
      blue: _basisClosed(channels.blue, t),
    );
  }

  double _basisClosed(List<double> values, double t) {
    final n = values.length;
    if (n == 1) return values[0];

    var normalizedT = t % 1;
    if (normalizedT < 0) {
      normalizedT += 1;
    }
    final scaledT = normalizedT * n;
    final scaledIndex = scaledT.floor();
    final i = scaledIndex % n;
    final f = scaledT - scaledIndex;

    final i0 = (i - 1 + n) % n;
    final i1 = i % n;
    final i2 = (i + 1) % n;
    final i3 = (i + 2) % n;

    final v0 = values[i0];
    final v1 = values[i1];
    final v2 = values[i2];
    final v3 = values[i3];

    return _basisValue(f, v0, v1, v2, v3);
  }

  double _basisValue(double f, double v0, double v1, double v2, double v3) {
    final f2 = f * f;
    final f3 = f2 * f;

    return clampUnit(
      ((1 - 3 * f + 3 * f2 - f3) * v0 + (4 - 6 * f2 + 3 * f3) * v1 + (1 + 3 * f + 3 * f2 - 3 * f3) * v2 + f3 * v3) / 6,
    );
  }

  @override
  double invert(List<Color> colors, Color curColor) {
    return invertBySearch(colors, curColor, (t) => lerp(colors, t));
  }
}
