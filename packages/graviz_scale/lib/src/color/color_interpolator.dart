import 'dart:math';
import 'dart:ui';

import 'package:d_util/d_util.dart';

import '../utils.dart';

abstract interface class ColorInterpolator {
  Color lerp(List<Color> colors, double t);

  /// 反向求当前颜色在颜色列表中的大致插值位置
  ///
  /// 注意：
  /// - 对 RGB 线性插值可近似视为稳定
  /// - 对 HSL/HCL/LAB/Basis 这类空间或样条插值，不一定存在解析反解
  /// - 这里统一采用“搜索最接近颜色”的方式近似求解
  double invert(List<Color> colors, Color curColor);
}

/// 颜色插值器共享的插值和反查工具
mixin ColorInterpolatorMixin {
  static const int _invertSamples = 256;
  static const int _invertRefineIterations = 24;

  /// 计算 t 所在的颜色分段和局部 t
  ({int index, double localT}) segmentOf(List<Color> colors, double t) {
    final normalizedT = clampT(t);
    if (colors.length == 1) {
      return (index: 0, localT: 0.0);
    }
    final scaled = normalizedT * (colors.length - 1);
    final index = min(scaled.floor(), colors.length - 2);
    final localT = scaled - index;
    return (index: index, localT: localT);
  }

  /// 在多段颜色列表中执行成对插值
  Color piecewiseLerp(List<Color> colors, double t, Color Function(Color a, Color b, double t) pairLerp) {
    normalizeColors(colors);
    if (colors.length == 1) return colors.first;
    final seg = segmentOf(colors, t);
    return pairLerp(colors[seg.index], colors[seg.index + 1], seg.localT);
  }

  /// 对 double 值做线性插值
  double lerpNumber(double a, double b, double t) => a + (b - a) * t;

  /// 对可能无效的数值做 D3 风格线性插值
  double lerpOptionalNumber(double a, double b, double t) {
    final d = b - a;
    if (d == 0 || d.isNaN) {
      return a.isNaN ? b : a;
    }
    return a + d * t;
  }

  double clampUnit(double value) => value.clamp(0.0, 1.0);

  /// 校验并返回颜色列表
  List<Color> normalizeColors(List<Color> colors) {
    if (colors.isEmpty) {
      throw ArgumentError.value(colors, 'colors', 'colors must not be empty');
    }
    return colors;
  }

  /// 将色相规整到 0 到 360 度之间
  double normalizeHue(double hue) {
    final normalized = hue % 360;
    if (normalized == 0) {
      return 0;
    }
    return normalized < 0 ? normalized + 360 : normalized;
  }

  /// 按最短路径插值色相
  double lerpHueShort(double a, double b, double t) {
    final d = b - a;
    if (d == 0 || d.isNaN) {
      return normalizeHue(a.isNaN ? b : a);
    }
    final dh = d > 180 || d < -180 ? d - 360 * (d / 360).round() : d;
    return normalizeHue(a + dh * t);
  }

  /// 按长路径插值色相
  double lerpHueLong(double a, double b, double t) {
    return normalizeHue(lerpOptionalNumber(a, b, t));
  }

  /// 计算两个颜色的平方距离
  double colorDistanceSquared(Color a, Color b) {
    final da = a.a - b.a;
    final dr = a.r - b.r;
    final dg = a.g - b.g;
    final db = a.b - b.b;
    return da * da + dr * dr + dg * dg + db * db;
  }

  /// 通过采样和局部搜索近似反查插值位置
  double invertBySearch(List<Color> colors, Color curColor, Color Function(double t) colorAt) {
    normalizeColors(colors);
    if (colors.length == 1) {
      return 0.0;
    }

    // 先粗采样
    var bestT = 0.0;
    var bestD = double.infinity;
    for (var i = 0; i <= _invertSamples; i++) {
      final t = i / _invertSamples;
      final d = colorDistanceSquared(colorAt(t), curColor);
      if (d < bestD) {
        bestD = d;
        bestT = t;
      }
    }

    // 再局部细化
    var left = max(0.0, bestT - 1 / _invertSamples);
    var right = min(1.0, bestT + 1 / _invertSamples);

    for (var i = 0; i < _invertRefineIterations; i++) {
      final m1 = left + (right - left) / 3;
      final m2 = right - (right - left) / 3;
      final d1 = colorDistanceSquared(colorAt(m1), curColor);
      final d2 = colorDistanceSquared(colorAt(m2), curColor);
      if (d1 <= d2) {
        right = m2;
      } else {
        left = m1;
      }
    }

    return (left + right) / 2;
  }

  /// 插值 alpha 通道
  double interpolateAlpha(Color a, Color b, double t) {
    return clampUnit(lerpNumber(a.a, b.a, t));
  }

  /// 从归一化 ARGB 通道创建颜色
  Color colorFromARGB({required double alpha, required double red, required double green, required double blue}) {
    return Color.from(alpha: clampUnit(alpha), red: clampUnit(red), green: clampUnit(green), blue: clampUnit(blue));
  }
}

class PaletteInterpolator implements ColorInterpolator {
  final Fun2<double, Color> palette;

  PaletteInterpolator(this.palette);

  @override
  double invert(List<Color> colors, Color curColor) {
    throw UnimplementedError();
  }

  @override
  Color lerp(List<Color> colors, double t) {
    return palette(t);
  }
}
