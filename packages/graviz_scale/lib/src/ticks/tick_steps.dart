import 'dart:math' as math;

import 'package:graviz_scale/src/utils.dart';

const _e10 = 7.0710678118654755;
const _e5 = 3.1622776601683795;
const _e2 = 1.4142135623730951;

abstract final class TickSteps {
  /// 从下标生成递增刻度。间距接近浮点分辨率时，保留有效小数并跳过重复值。
  static List<num> ticksFromStep(num start, num step, int count) {
    final end = start + (count - 1) * step;
    final narrow = step <= math.max(start.abs(), end.abs()) * 1e-13;
    if (!narrow) {
      return List<num>.generate(
        count,
        (i) => ScaleUtils.prettyNumber(start + i * step),
      );
    }
    final ticks = <num>[];
    for (var i = 0; i < count; i++) {
      final tick = start + i * step;
      if (ticks.isEmpty || tick > ticks.last) ticks.add(tick);
    }
    return ticks;
  }

  /// 计算用于生成整数倍 tick 的增量
  static num tickIncrement(num start, num stop, int count) {
    if (count <= 0 || start == stop) return 0;
    final step = (stop - start) / count;
    if (step == 0 || !step.isFinite) return 0;
    final power = (math.log(step) / math.ln10).floor();
    final error = step / ScaleUtils.pow10(power);
    if (power >= 0) {
      return (error >= _e10
              ? 10
              : error >= _e5
              ? 5
              : error >= _e2
              ? 2
              : 1) *
          ScaleUtils.pow10(power);
    }
    return -ScaleUtils.pow10(-power) /
        (error >= _e10
            ? 10
            : error >= _e5
            ? 5
            : error >= _e2
            ? 2
            : 1);
  }

  /// 计算更适合展示的 tick 步长
  static num tickStep(num start, num stop, int count) {
    if (count <= 0 || start == stop) return 0;
    final step0 = (stop - start).abs() / count;
    if (step0 == 0 || !step0.isFinite) return 0;
    var step1 = ScaleUtils.pow10((math.log(step0) / math.ln10).floor());
    final error = step0 / step1;
    if (error >= _e10) {
      step1 *= 10;
    } else if (error >= _e5) {
      step1 *= 5;
    } else if (error >= _e2) {
      step1 *= 2;
    }
    return stop < start ? -step1 : step1;
  }
}
