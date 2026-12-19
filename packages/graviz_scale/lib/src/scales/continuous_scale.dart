import 'dart:math' as math;

import 'package:d_util/d_util.dart' hide asNum;
import 'package:flutter/foundation.dart';
import 'package:graviz_scale/graviz_scale.dart';

import '../ticks/d3_linear.dart' show insertBreaksToTicks;

/// 将连续 domain 映射到连续 range 的尺度基类
abstract class ContinuousScale<D, R> extends TickScale<D, R, D?> {
  R? unknown;
  bool nice;
  bool clamp;
  bool round;
  Object Function(num t) Function(Object a, Object b) interpolate;
  int tickCount;
  List<BreakOptions>? breaks;

  _NumberMap? _directOutput;
  _NumberMap? _directInput;

  @protected
  late ScaleTransform output;

  @protected
  late ScaleTransform input;

  ContinuousScale({
    required super.domain,
    required super.range,
    required this.unknown,
    required super.tickMethod,
    required super.niceTickMethod,
    this.nice = false,
    this.clamp = false,
    this.round = false,
    this.interpolate = ScaleUtils.createInterpolateValue,
    this.tickCount = 5,
    this.breaks,
  }) {
    rebuild();
  }

  /// 选择正向和反向变换函数
  List<ScaleTransform> chooseTransforms();

  /// 获取 tick 方法配置
  TickOption? getTickOption() => null;

  /// 将 domain 值转换成 tick 方法使用的数值
  @protected
  num domainToTickValue(D value) => asNum(value);

  /// 将 tick 数值转换回 domain 值
  @protected
  D tickValueToDomain(num value) => value as D;

  @override
  R? map(D x) {
    if (!ScaleUtils.isValid(x)) return unknown;
    final direct = _directOutput;
    if (direct != null && x is num) return direct.map(x.toDouble()) as R;
    return output(x) as R?;
  }

  @override
  D? invert(R x) {
    if (!ScaleUtils.isValid(x)) return null;
    final direct = _directInput;
    if (direct != null && x is num) return direct.map(x.toDouble()) as D;
    return input(x) as D?;
  }

  @override
  List<D> getTicks() {
    return tickMethod
        .ticks(
          domainToTickValue(domain.first),
          domainToTickValue(domain.last),
          tickCount,
          getTickOption(),
        )
        .map(tickValueToDomain)
        .toList();
  }

  @override
  AxisShowData computeShowData(AxisComputeOption options) {
    final queryRange = options.queryRange(isCategory: false);
    final values = _axisTickValues(options, queryRange);
    final domainMin = math.min(
      domainToTickValue(domain.first),
      domainToTickValue(domain.last),
    );
    final domainMax = math.max(
      domainToTickValue(domain.first),
      domainToTickValue(domain.last),
    );
    final domainEps = (domainMax - domainMin).abs() * 1e-9;

    final pairs = <({double value, double pos})>[];
    for (final value in values) {
      if (value < domainMin - domainEps || value > domainMax + domainEps) {
        continue;
      }
      final mapped = map(tickValueToDomain(value));
      if (mapped is! num ||
          !mapped.isFinite ||
          !isNearRange(mapped.toDouble(), queryRange)) {
        continue;
      }
      pairs.add((
        value: fixFloatingError(value.toDouble()),
        pos: mapped.clamp(0.0, 1.0).toDouble(),
      ));
    }

    pairs.sort((a, b) => a.pos.compareTo(b.pos));
    final uniquePairs = uniqueSortedByPos(pairs);
    final bands = continuousBandsFromSorted(uniquePairs);
    final ticks = <ScaleData>[];
    for (var i = 0; i < uniquePairs.length; i++) {
      final pair = uniquePairs[i];
      final ownerBand = bands.isEmpty
          ? ScaleBand(index: 0, allBandCount: 0, start: pair.pos, end: pair.pos)
          : bands[math.min(i, bands.length - 1)];
      ticks.add(
        ScaleData(
          index: i,
          allIndex: uniquePairs.length,
          pos: Normalized(pair.pos),
          band: ownerBand,
          value: pair.value,
        ),
      );
    }
    return indexedAxisResult(
      options,
      queryRange: queryRange,
      data: ticks,
      bands: bands,
    );
  }

  List<num> _axisTickValues(AxisComputeOption options, NormalizedRange query) {
    final first = asNum(range.first);
    final last = asNum(range.last);
    if (first == last) return [domainToTickValue(domain.first)];
    final lo = math.max(query.begin.value, math.min(first, last)).toDouble();
    final hi = math.min(query.end.value, math.max(first, last)).toDouble();
    if (lo > hi) return const [];
    final a = _axisValueAt(lo);
    final b = _axisValueAt(hi);
    if (a == b) return [a];
    final start = math.min(a, b);
    final stop = math.max(a, b);
    final count = options.splitCountFor(query);
    double? positive(double? value) =>
        value != null && value.isFinite && value > 0 ? value : null;
    final interval = positive(options.interval);
    final minInterval = positive(options.minInterval);
    final maxInterval = positive(options.maxInterval);
    if (interval != null || minInterval != null || maxInterval != null) {
      final nice = LinearNice.nice(
        start,
        stop,
        start0: false,
        splitCount: count,
        interval: interval,
        minInterval: minInterval,
        maxInterval: maxInterval,
      );
      // 过小的固定间隔可能生成远超视口容量的刻度。
      if ((nice.maxValue - nice.minValue) / nice.interval <= 10000) {
        return insertBreaksToTicks(nice.asList(), breaks);
      }
    }
    if (breaks?.isNotEmpty == true) {
      return TickMethods.d3Ticks.ticks(
        start,
        stop,
        count,
        D3LinearTickOptions(breaks: breaks!),
      );
    }
    return tickMethod.ticks(start, stop, count, getTickOption());
  }

  double _axisValueAt(double pos) {
    if (pos == range.first) return domainToTickValue(domain.first).toDouble();
    if (pos == range.last) return domainToTickValue(domain.last).toDouble();
    final value = invert(pos as R);
    if (value != null) {
      return fixFloatingError(domainToTickValue(value).toDouble());
    }

    // 单向插值器没有解析逆映射，按单调输出定位视口。
    var a = domainToTickValue(domain.first).toDouble();
    var b = domainToTickValue(domain.last).toDouble();
    final ascending = asNum(range.first) < asNum(range.last);
    for (var i = 0; i < 54; i++) {
      final mid = (a + b) / 2;
      final mapped = asNum(map(tickValueToDomain(mid)));
      if (mapped == pos) return mid;
      if ((mapped < pos) == ascending) {
        a = mid;
      } else {
        b = mid;
      }
    }
    return fixFloatingError((a + b) / 2);
  }

  void update({
    List<D>? domain,
    List<R>? range,
    R? unknown,
    bool? nice,
    bool? clamp,
    bool? round,
    Object Function(num t) Function(Object a, Object b)? interpolate,
    int? tickCount,
    TickMethod? tickMethod,
    TickMethod? niceTickMethod,
    List<BreakOptions>? breaks,
  }) {
    if (domain != null) setDomain(domain);
    if (range != null) setRange(range);
    if (unknown != null) this.unknown = unknown;
    if (nice != null) this.nice = nice;
    if (clamp != null) this.clamp = clamp;
    if (round != null) this.round = round;
    if (interpolate != null) this.interpolate = interpolate;
    if (tickCount != null) this.tickCount = tickCount;
    if (tickMethod != null) this.tickMethod = tickMethod;
    if (niceTickMethod != null) this.niceTickMethod = niceTickMethod;
    if (breaks != null) this.breaks = breaks;
    rebuild();
  }

  /// 在启用 nice 时扩展 domain 到友好边界
  @protected
  void prepareDomainAndRange() {
    if (!nice || breaks?.isNotEmpty == true) return;
    final ends = niceTickMethod.ticks(
      domainToTickValue(domain.first),
      domainToTickValue(domain.last),
      tickCount,
      getTickOption(),
    );
    if (ends.length < 2) return;
    setDomain([
      tickValueToDomain(ends.first),
      ...domain.getRange(1, domain.length - 1),
      tickValueToDomain(ends.last),
    ]);
  }

  ScaleTransform chooseClamp(ScaleTransform transform) {
    if (!clamp) return identity;
    final last = math.min(domain.length, range.length) - 1;
    final limit = ScaleUtils.createClamp(
      asNum(transform(domain.first)),
      asNum(transform(domain[last])),
    );
    return (x) => limit(asNum(x));
  }

  @protected
  static Object? identity(Object? x) => x;

  @override
  void rebuild() {
    if (domain.length < 2 || range.length < 2) {
      throw ArgumentError(
        'Continuous scales require at least two domain and range values',
      );
    }
    prepareDomainAndRange();
    final count = math.min(domain.length, range.length);
    final transforms = chooseTransforms();
    final transform = transforms.first;
    final untransform = transforms.last;
    final d = [
      for (var i = 0; i < count; i++) asNum(transform(domain[i])).toDouble(),
    ];
    final r = [for (var i = 0; i < count; i++) asNum(range[i]).toDouble()];
    final custom = interpolate == ScaleUtils.createInterpolateValue
        ? null
        : interpolate;
    final forward = _NumberMap.build(
      d,
      r,
      clamp,
      round,
      custom == null
          ? null
          : List.generate(
              count - 1,
              (i) => d.first > d.last
                  ? custom(
                      range[count - 1 - i] as Object,
                      range[count - 2 - i] as Object,
                    )
                  : custom(range[i] as Object, range[i + 1] as Object),
            ),
    );
    final directInverse = untransform == identity;
    final backward = _NumberMap.build(
      r,
      d,
      directInverse && clamp,
      false,
      null,
    );
    final lo = math.min(d.first, d.last);
    final hi = math.max(d.first, d.last);
    final limit = clamp;
    output = (x) => forward.map(asNum(transform(x)).toDouble());
    input = (x) {
      final value = backward.map(asNum(x).toDouble());
      return untransform(limit ? value.clamp(lo, hi) : value);
    };
    _directOutput = transform == identity ? forward : null;
    // 线性反查时，截断输入范围等价于截断反查结果。
    _directInput = directInverse ? backward : null;
  }
}

typedef _Interpolator = Object Function(num);

/// 构建时统一为升序，常用的两端点线性映射只保存标量
abstract class _NumberMap {
  final bool clamp;
  final bool round;
  _NumberMap(this.clamp, this.round);

  num map(double x);

  static _NumberMap build(
    List<double> from,
    List<double> to,
    bool clamp,
    bool round,
    List<_Interpolator>? custom,
  ) {
    final reverse = from.first > from.last;
    final x = reverse ? from.reversed.toList() : from;
    final y = reverse ? to.reversed.toList() : to;
    if (x.length == 2 && custom == null) {
      return _LinearMap(x.first, x.last, y.first, y.last, clamp, round);
    }
    return _SegmentMap(x, y, clamp, round, custom);
  }
}

final class _LinearMap extends _NumberMap {
  final double x0, x1, y0, y1, invSpan, span;
  _LinearMap(this.x0, this.x1, this.y0, this.y1, super.clamp, super.round)
    : invSpan = x1 == x0 ? 0 : 1 / (x1 - x0),
      span = y1 - y0;

  @override
  num map(double x) {
    final double value;
    if (x0 == x1) {
      value = (y0 + y1) * 0.5;
    } else if (x == x0 || (clamp && x < x0)) {
      value = y0;
    } else if (x == x1 || (clamp && x > x1)) {
      value = y1;
    } else {
      value = y0 + (x - x0) * invSpan * span;
    }
    return round && value.isFinite ? value.round() : value;
  }
}

final class _SegmentMap extends _NumberMap {
  final Float64List x, y, invSpan, span;
  final List<_Interpolator>? interpolators;

  _SegmentMap(
    List<double> from,
    List<double> to,
    super.clamp,
    super.round,
    this.interpolators,
  ) : x = Float64List.fromList(from),
      y = Float64List.fromList(to),
      invSpan = Float64List(from.length - 1),
      span = Float64List(from.length - 1) {
    for (var i = 0; i < span.length; i++) {
      invSpan[i] = x[i] == x[i + 1] ? 0 : 1 / (x[i + 1] - x[i]);
      span[i] = y[i + 1] - y[i];
    }
  }

  @override
  num map(double value) {
    if (clamp) value = value.clamp(x.first, x.last);
    var i = 0;
    var hi = span.length;
    while (i + 1 < hi) {
      final mid = (i + hi) >> 1;
      if (value < x[mid]) {
        hi = mid;
      } else {
        i = mid;
      }
    }
    final t = invSpan[i] == 0
        ? 0.5
        : value == x[i + 1]
        ? 1.0
        : (value - x[i]) * invSpan[i];
    final custom = interpolators;
    final result = custom == null
        ? (t == 1 ? y[i + 1] : y[i] + t * span[i])
        : custom[i](t) as num;
    return round && result.isFinite ? result.round() : result;
  }
}
