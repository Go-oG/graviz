import 'dart:math' as math;

import 'package:graviz_scale/src/utils.dart';

import 'tick_method.dart';
import 'tick_steps.dart';

/// Wilkinson Extended tick 配置
class WilkinsonTickOptions implements TickOption {
  /// 为 true 时要求 tick 范围覆盖原始数据范围
  final bool onlyLoose;

  /// 候选友好系数列表
  final List<num> qValues;

  /// 评分权重列表
  final List<num> weights;

  const WilkinsonTickOptions({
    this.onlyLoose = true,
    this.qValues = const [1, 5, 2, 2.5, 4, 3],
    this.weights = const [0.25, 0.2, 0.5, 0.05],
  });
}

/// Wilkinson Extended 评分策略的 tick 生成算法
class WilkinsonTickMethod implements TickMethod {
  const WilkinsonTickMethod();

  /// 生成 Wilkinson Extended 风格 tick
  ///
  /// [dMin] 为数据范围最小值
  /// [dMax] 为数据范围最大值
  /// [n] 为期望 tick 数量，默认 5
  /// [options] 为 Wilkinson Extended tick 配置
  @override
  List<num> ticks(num dMin, num dMax, [int? n = 5, TickOption? options]) {
    final extendedOptions = options is WilkinsonTickOptions
        ? options
        : const WilkinsonTickOptions();
    final loose = extendedOptions.onlyLoose;
    final q = extendedOptions.qValues;
    final w = extendedOptions.weights;
    final m = n ?? 5;
    if (!dMin.isFinite || !dMax.isFinite || m <= 0) return [];
    if (m == 1 || dMin == dMax) return [dMin];
    if (dMin > dMax) return ticks(dMax, dMin, m, options).reversed.toList();
    final span = dMax.toDouble() - dMin;
    if (!span.isFinite || span < 1e-15 || q.isEmpty) return [dMin, dMax];
    if (w.length != 4 ||
        w.any((e) => !e.isFinite || e < 0) ||
        q.any((e) => !e.isFinite || e <= 0)) {
      throw ArgumentError(
        'Expected positive factors and four nonnegative weights',
      );
    }
    final ws = w[0].toDouble(),
        wc = w[1].toDouble(),
        wd = w[2].toDouble(),
        wl = w[3].toDouble();
    const eps = 2.220446049250313e-14;
    final scale = span * 0.1;
    final divisor = math.max(1, q.length - 1);
    var bestScore = -2.0;
    var bestMin = 0.0;
    var bestStep = 0.0;
    var bestCount = 0;
    // 单调上界已经低于当前最优值时，后续候选无需评分。
    search:
    for (var j = 1; j < 1000; j++) {
      for (var i = 0; i < q.length; i++) {
        final value = q[i].toDouble();
        final sm = 2 - i / divisor - j;
        if (ws * sm + wc + wd + wl < bestScore) break search;
        for (var k = 2; k < 1000; k++) {
          final dm = k >= m ? 2 - (k - 1) / (m - 1) : 1.0;
          final upper = ws * sm + wd * dm + wl;
          if (upper + wc < bestScore) break;
          final delta = span / (k + 1) / j / value;
          if (delta <= 0 || !delta.isFinite) continue;
          final z = (math.log(delta) / math.ln10).ceil();
          var step = j * value * ScaleUtils.pow10(z).toDouble();
          while (step > 0 && step.isFinite) {
            final length = step * (k - 1);
            final excess = math.max(0.0, length - span) / (2 * scale);
            if (!length.isFinite ||
                upper + wc * (1 - excess * excess) < bestScore) {
              break;
            }
            final minStart = ((dMax / step).floorToDouble() - (k - 1)) * j;
            final maxStart = (dMin / step).ceilToDouble() * j;
            final unit = step / j;
            // 大索引可能无法用 double 表示相邻整数，只递增局部偏移量。
            final limit = maxStart - minStart;
            for (var offset = 0; offset <= limit; offset++) {
              final lMin = (minStart + offset) * unit;
              final lMax = lMin + length;
              if (loose && (lMin > dMin || lMax < dMax)) continue;
              final r = lMin % step;
              final simple =
                  (r < eps || step - r < eps) && lMin <= 0 && lMax >= 0
                  ? sm
                  : sm - 1;
              final a = (dMax - lMax) / scale;
              final b = (dMin - lMin) / scale;
              final coverage = 1 - 0.5 * (a * a + b * b);
              final ratio =
                  (math.max(lMax, dMax) - math.min(dMin, lMin)) /
                  ((m - 1) * step);
              final density = 2 - math.max(ratio, 1 / ratio);
              final score = ws * simple + wc * coverage + wd * density + wl;
              if (score > bestScore) {
                bestMin = lMin;
                bestStep = step;
                bestCount = k;
                bestScore = score;
              }
            }
            if (wc == 0 && length >= span) break;
            step *= 10;
          }
          if (wd == 0 && k >= m) break;
        }
      }
      if (ws == 0) break;
    }
    if (bestCount == 0) return [dMin, dMax];
    return TickSteps.ticksFromStep(bestMin, bestStep, bestCount);
  }
}
