import 'dart:math' as math;

import '../ticks/tick_method.dart';
import '../types.dart';
import '../utils.dart';
import 'base_scale.dart';

/// 根据阈值列表将数值映射到离散 range 的尺度
class ThresholdScale<Out> extends TickScale<num, Out?, List<num?>> {
  Out? unknown;
  int n = 0;
  List<num> thresholds = [];

  ThresholdScale({
    super.domain = const [0.5],
    required super.range,
    this.unknown,
    super.tickMethod = TickMethods.wilkinsonExtended,
    super.niceTickMethod = TickMethods.wilkinsonExtended,
  }) {
    rebuild();
  }

  @override
  void rebuild() {
    n = math.min(domain.length, range.length - 1);
    thresholds = List<num>.from(domain);
  }

  @override
  Out? map(num x) {
    if (!ScaleUtils.isValid(x)) return unknown;
    final index = ScaleUtils.bisect(thresholds, asNum(x), 0, n);
    return range[index];
  }

  @override
  List<num?> invert(Out? y) {
    final index = range.indexOf(y);
    return [
      index - 1 >= 0 ? thresholds[index - 1] : null,
      index >= 0 && index < thresholds.length ? thresholds[index] : null,
    ];
  }

  @override
  ScaleType get scaleType => ScaleType.threshold;

  @override
  List<num> getTicks() => domain.isEmpty ? const [] : tickMethod.ticks(domain.first, domain.last, n);
}
