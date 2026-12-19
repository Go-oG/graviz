import 'dart:math' as math;

import 'package:flutter/foundation.dart' show protected;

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
    n = math.max(0, math.min(domain.length, range.length - 1));
    thresholds = domain.take(n).toList(growable: false);
  }

  void update({
    List<num>? domain,
    List<Out?>? range,
    Out? unknown,
    TickMethod? tickMethod,
    TickMethod? niceTickMethod,
  }) {
    if (domain != null) setDomain(domain);
    if (range != null) setRange(range);
    if (unknown != null) this.unknown = unknown;
    if (tickMethod != null) this.tickMethod = tickMethod;
    if (niceTickMethod != null) this.niceTickMethod = niceTickMethod;
    rebuild();
  }

  @override
  Out? map(num x) {
    if (range.isEmpty || !ScaleUtils.isValid(x)) return unknown;
    if (n > 0 && domain.first > domain.last) {
      var lo = 0;
      var hi = n;
      while (lo < hi) {
        final mid = (lo + hi) >> 1;
        if (thresholds[mid] < x) {
          hi = mid;
        } else {
          lo = mid + 1;
        }
      }
      return range[lo];
    }
    return range[ScaleUtils.bisect(thresholds, x, 0, n)];
  }

  @override
  List<num?> invert(Out? y) => invertInterval(y);

  /// 首尾分箱可使用有界数据域，找不到值时始终返回空区间。
  @protected
  List<num?> invertInterval(Out? y, {num? lower, num? upper}) {
    final index = range.indexOf(y);
    if (index < 0 || index > n) return [null, null];
    return [
      index == 0 ? lower : thresholds[index - 1],
      index == n ? upper : thresholds[index],
    ];
  }

  @override
  ScaleType get scaleType => ScaleType.threshold;

  @override
  List<num> getTicks() => domain.isEmpty
      ? const []
      : tickMethod.ticks(domain.first, domain.last, n);
}
