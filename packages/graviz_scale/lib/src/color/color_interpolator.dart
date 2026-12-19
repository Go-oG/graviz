import 'dart:math';
import 'dart:ui';

import 'package:d_util/d_util.dart';

import '../utils.dart';
import 'interpolator/hue.dart';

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
  Color piecewiseLerp(
    List<Color> colors,
    double t,
    Color Function(Color a, Color b, double t) pairLerp,
  ) {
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
  double normalizeHue(double hue) => const HueInterpolator().normalize(hue);

  double lerpHueShort(double a, double b, double t) =>
      const HueInterpolator().lerp(a, b, t);

  double lerpHueLong(double a, double b, double t) =>
      const HueInterpolator().lerp(a, b, t, useLong: true);

  double colorDistanceSquared(Color a, Color b) => _distanceSquared(a, b);

  /// 通过采样和局部搜索近似反查插值位置
  double invertBySearch(
    List<Color> colors,
    Color curColor,
    Color Function(double t) colorAt,
  ) {
    normalizeColors(colors);
    return colors.length == 1 ? 0 : _search(curColor, colorAt);
  }

  /// 插值 alpha 通道
  double interpolateAlpha(Color a, Color b, double t) {
    return clampUnit(lerpNumber(a.a, b.a, t));
  }

  /// 从归一化 ARGB 通道创建颜色
  Color colorFromARGB({
    required double alpha,
    required double red,
    required double green,
    required double blue,
  }) {
    return Color.from(
      alpha: clampUnit(alpha),
      red: clampUnit(red),
      green: clampUnit(green),
      blue: clampUnit(blue),
    );
  }
}

class PaletteInterpolator implements ColorInterpolator {
  final Fun2<double, Color> palette;

  const PaletteInterpolator(this.palette);

  @override
  double invert(List<Color> colors, Color curColor) {
    return _search(curColor, palette);
  }

  @override
  Color lerp(List<Color> colors, double t) {
    return palette(t);
  }
}

double _distanceSquared(Color a, Color b) {
  final da = a.a - b.a, dr = a.r - b.r, dg = a.g - b.g, db = a.b - b.b;
  return da * da + dr * dr + dg * dg + db * db;
}

/// 先全局采样，再用黄金分割复用每轮的一个采样点。保留已找到的最佳结果
double _search(Color target, Color Function(double) sample) {
  const count = 256;
  var bestT = 0.0;
  var bestDistance = double.infinity;
  double evaluate(double t) {
    final distance = _distanceSquared(sample(t), target);
    if (distance < bestDistance) {
      bestT = t;
      bestDistance = distance;
    }
    return distance;
  }

  for (var i = 0; i <= count; i++) {
    if (evaluate(i / count) == 0) return bestT;
  }
  var left = max(0.0, bestT - 1 / count);
  var right = min(1.0, bestT + 1 / count);
  const ratio = 0.6180339887498949;
  var a = right - ratio * (right - left);
  var b = left + ratio * (right - left);
  var da = evaluate(a);
  var db = evaluate(b);
  for (var i = 0; i < 23; i++) {
    if (da <= db) {
      right = b;
      b = a;
      db = da;
      a = right - ratio * (right - left);
      da = evaluate(a);
    } else {
      left = a;
      a = b;
      da = db;
      b = left + ratio * (right - left);
      db = evaluate(b);
    }
  }
  return bestT;
}

/// 固定色标的采样和反查。可选查找表用相邻样本做 RGB 近似插值
final class CompiledColorRamp {
  final Color Function(double) _sample;
  final double Function(Color)? _invert;

  const CompiledColorRamp(this._sample, {double Function(Color)? invert})
    : _invert = invert;

  Color call(double t) => _sample(t);
  double invert(Color color) {
    final inverse = _invert;
    if (inverse != null) {
      try {
        return inverse(color);
      } on UnsupportedError {
        // 第三方插值器可能只提供正向映射。
      }
    }
    return _search(color, _sample);
  }

  CompiledColorRamp withLookupTable(int size) {
    if (size < 2) {
      throw ArgumentError.value(size, 'size', 'Expected at least two samples');
    }
    final samples = List<Color>.generate(
      size,
      (i) => _sample(i / (size - 1)),
      growable: false,
    );
    return CompiledColorRamp((t) {
      final index = clampT(t) * (size - 1);
      final i = index.floor();
      if (i == size - 1 || index == i) return samples[i];
      return Color.lerp(samples[i], samples[i + 1], index - i)!;
    });
  }
}

/// 扩展方法保留第三方 ColorInterpolator 的原有接口
extension ColorRampCompilation on ColorInterpolator {
  CompiledColorRamp compile(List<Color> colors, {int? lutSize}) {
    final source = List<Color>.unmodifiable(colors);
    final ramp = switch (this) {
      ColorSpaceInterpolator space => space.prepare(source),
      PaletteInterpolator p => CompiledColorRamp(p.palette),
      _ => CompiledColorRamp(
        (t) => lerp(source, t),
        invert: (color) => invert(source, color),
      ),
    };
    return lutSize == null ? ramp : ramp.withLookupTable(lutSize);
  }
}

/// 颜色空间插值器 直接调用只读取当前两个端点，编译后复用所有端点的转换结果
abstract class ColorSpaceInterpolator<T>
    with ColorInterpolatorMixin
    implements ColorInterpolator {
  const ColorSpaceInterpolator();

  T convert(Color color);

  Color mix(T a, T b, double alpha, double t);

  @override
  Color lerp(List<Color> colors, double t) {
    normalizeColors(colors);
    if (colors.length == 1) return colors.first;
    final seg = segmentOf(colors, t);
    final a = colors[seg.index], b = colors[seg.index + 1];
    return mix(
      convert(a),
      convert(b),
      interpolateAlpha(a, b, seg.localT),
      seg.localT,
    );
  }

  CompiledColorRamp prepare(List<Color> colors) {
    normalizeColors(colors);
    if (colors.length == 1) {
      return CompiledColorRamp((_) => colors.first, invert: (_) => 0);
    }
    final points = colors.map(convert).toList(growable: false);
    final last = colors.length - 1;
    return CompiledColorRamp((t) {
      final value = clampT(t) * last;
      final i = min(value.floor(), last - 1);
      final u = value - i;
      return mix(
        points[i],
        points[i + 1],
        interpolateAlpha(colors[i], colors[i + 1], u),
        u,
      );
    });
  }

  @override
  double invert(List<Color> colors, Color curColor) =>
      prepare(colors).invert(curColor);
}
