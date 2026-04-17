import 'dart:math' as math;

import 'package:graviz_scale/graviz_scale.dart';

/// R pretty 风格的 tick 生成算法
class RPrettyTickMethod implements TickMethod {
  const RPrettyTickMethod();

  /// [min] 为数据范围最小值
  /// [max] 为数据范围最大值
  /// [m] 为期望 tick 数量，默认 5
  /// [options] 当前未使用，保留给统一接口
  @override
  List<num> ticks(num min, num max, [int? m = 5, TickOption? options]) {
    if (min == max) return [min];
    final n = (m ?? 5) < 0 ? 0 : (m ?? 5).round();
    if (n == 0) return [];
    const h = 1.5;
    const h5 = 0.5 + 1.5 * h;
    final c = (max - min) / n;
    final base = ScaleUtils.pow10((math.log(c) / math.ln10).floor());
    var unit = base;
    if (2 * base - c < h * (c - unit)) {
      unit = 2 * base;
      if (5 * base - c < h5 * (c - unit)) {
        unit = 5 * base;
        if (10 * base - c < h * (c - unit)) unit = 10 * base;
      }
    }
    final nu = (max / unit).ceil();
    final ns = (min / unit).floor();
    final hi = math.max(nu * unit, max);
    final lo = math.min(ns * unit, min);
    final size = ((hi - lo) / unit).floor() + 1;
    return List<num>.generate(size, (i) => ScaleUtils.prettyNumber(lo + i * unit));
  }
}
