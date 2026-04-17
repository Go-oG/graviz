import 'dart:math' as math;

import 'package:graviz_scale/src/utils.dart';

import 'tick_method.dart';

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
    final extendedOptions = options is WilkinsonTickOptions ? options : const WilkinsonTickOptions();
    final loose = extendedOptions.onlyLoose;
    final q = extendedOptions.qValues;
    final w = extendedOptions.weights;
    final m = (n ?? 5) < 0 ? 0 : (n ?? 5).round();
    if (dMin.isNaN || dMax.isNaN || m == 0) return [];
    if (dMax - dMin < 1e-15 || m == 1) return [dMin];
    const eps = 2.220446049250313e-16 * 100;

    num mod(num a, num b) => ((a % b) + b) % b;
    num roundLocal(num value) => (value * 1e12).round() / 1e12;
    num simplicity(num value, int j, num lmin, num lmax, num lstep) {
      final index = q.indexOf(value);
      var v = 0;
      final r = mod(lmin, lstep);
      if ((r < eps || lstep - r < eps) && lmin <= 0 && lmax >= 0) v = 1;
      return 1 - index / (q.length - 1) - j + v;
    }

    num simplicityMax(num value, int j) {
      final index = q.indexOf(value);
      return 1 - index / (q.length - 1) - j + 1;
    }

    num density(int k, int target, num dataMin, num dataMax, num lMin, num lMax) {
      final r = (k - 1) / (lMax - lMin);
      final rt = (target - 1) / (math.max(lMax, dataMax) - math.min(dataMin, lMin));
      return 2 - math.max(r / rt, rt / r);
    }

    num densityMax(int k, int target) => k >= target ? 2 - (k - 1) / (target - 1) : 1;
    num coverage(num dataMin, num dataMax, num lMin, num lMax) {
      final range = dataMax - dataMin;
      return 1 - (0.5 * (math.pow(dataMax - lMax, 2) + math.pow(dataMin - lMin, 2))) / math.pow(0.1 * range, 2);
    }

    num coverageMax(num dataMin, num dataMax, num span) {
      final range = dataMax - dataMin;
      if (span > range) {
        final half = (span - range) / 2;
        return 1 - math.pow(half, 2) / math.pow(0.1 * range, 2);
      }
      return 1;
    }

    final best = {'score': -2.0, 'lmin': 0.0, 'lmax': 0.0, 'lstep': 0.0};
    var j = 1;
    while (j < 1000) {
      var stopJ = false;
      for (final value in q) {
        final sm = simplicityMax(value, j);
        if (w[0] * sm + w[1] + w[2] + w[3] < best['score']!) {
          stopJ = true;
          break;
        }
        var k = 2;
        while (k < 1000) {
          final dm = densityMax(k, m);
          if (w[0] * sm + w[1] + w[2] * dm + w[3] < best['score']!) {
            break;
          }
          final delta = (dMax - dMin) / (k + 1) / j / value;
          var z = (math.log(delta) / math.ln10).ceil();
          while (z < 1000) {
            final step = j * value * ScaleUtils.pow10(z);
            final cm = coverageMax(dMin, dMax, step * (k - 1));
            if (w[0] * sm + w[1] * cm + w[2] * dm + w[3] < best['score']!) {
              break;
            }
            final minStart = (dMax / step).floor() * j - (k - 1) * j;
            final maxStart = (dMin / step).ceil() * j;
            if (minStart <= maxStart) {
              for (var start = minStart; start <= maxStart; start += 1) {
                final lMin = start * (step / j);
                final lMax = lMin + step * (k - 1);
                final score =
                    w[0] * simplicity(value, j, lMin, lMax, step) +
                    w[1] * coverage(dMin, dMax, lMin, lMax) +
                    w[2] * density(k, m, dMin, dMax, lMin, lMax) +
                    w[3];
                if (score > best['score']! && (!loose || (lMin <= dMin && lMax >= dMax))) {
                  best['lmin'] = lMin.toDouble();
                  best['lmax'] = lMax.toDouble();
                  best['lstep'] = step.toDouble();
                  best['score'] = score.toDouble();
                }
              }
            }
            z += 1;
          }
          k += 1;
        }
      }
      if (stopJ) break;
      j += 1;
    }
    final lmax = ScaleUtils.prettyNumber(best['lmax']!);
    final lmin = ScaleUtils.prettyNumber(best['lmin']!);
    final lstep = ScaleUtils.prettyNumber(best['lstep']!);
    final tickCount = roundLocal((lmax - lmin) / lstep).floor() + 1;
    final ticks = <num>[lmin];
    for (var i = 1; i < tickCount; i += 1) {
      ticks.add(ScaleUtils.prettyNumber(ticks[i - 1] + lstep));
    }
    return ticks;
  }
}
