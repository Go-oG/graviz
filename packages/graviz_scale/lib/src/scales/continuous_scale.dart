import 'dart:math' as math;

import 'package:d_util/d_util.dart' hide asNum;
import 'package:flutter/foundation.dart';
import 'package:graviz_scale/graviz_scale.dart';

/// 将连续 domain 映射到连续 range 的尺度基类
abstract class ContinuousScale<D, R> extends TickScale<D, R, D?> {
  R? unknown;
  bool nice;
  bool clamp;
  bool round;
  Object Function(num t) Function(Object a, Object b) interpolate;
  int tickCount;
  List<BreakOptions>? breaks;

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
    return output(x) as R?;
  }

  @override
  D? invert(R x) {
    if (!ScaleUtils.isValid(x)) return null;
    return input(x) as D?;
  }

  @override
  List<D> getTicks() {
    return tickMethod
        .ticks(domainToTickValue(domain.first), domainToTickValue(domain.last), tickCount, getTickOption())
        .map(tickValueToDomain)
        .toList();
  }

  @override
  AxisShowData computeShowData(AxisComputeOption options) {
    final queryRange = options.queryRange(isCategory: false);
    final values = _axisTickValues(options);
    final domainNums = domain.map(asNum).toList(growable: false);
    final domainMin = domainNums.reduce(math.min).toDouble();
    final domainMax = domainNums.reduce(math.max).toDouble();

    final pairs = <({double value, double pos})>[];
    for (final value in values) {
      if (value < domainMin - 1e-9 || value > domainMax + 1e-9) {
        continue;
      }
      final pos = mapDomainPosition(value);
      if (pos == null || !isNearRange(pos, queryRange)) continue;
      pairs.add((value: fixFloatingError(value), pos: pos));
    }

    pairs.sort((a, b) => a.pos.compareTo(b.pos));
    final uniquePairs = uniqueSortedByPos(pairs);
    final bands = continuousBandsFromSorted(uniquePairs);
    final ticks = <ScaleData>[];
    final labels = <ScaleData>[];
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
      labels.add(
        ScaleData(
          index: i,
          allIndex: uniquePairs.length,
          pos: Normalized(pair.pos),
          band: ownerBand,
          value: pair.value,
        ),
      );
    }

    return buildAxisResult(options, queryRange: queryRange, ticks: ticks, domains: labels, bands: bands);
  }

  List<double> _axisTickValues(AxisComputeOption options) {
    try {
      return getTicks().whereType<num>().map((e) => e.toDouble()).toList(growable: false);
    } catch (_) {
      final domains = domain.whereType<num>().map((e) => e.toDouble()).toList(growable: false);
      if (domains.length >= 2) {
        return _linearNiceValues(
          domains.reduce(math.min),
          domains.reduce(math.max),
          splitCount: options.effectiveSplitCount,
          minInterval: options.minInterval,
          maxInterval: options.maxInterval,
          interval: options.interval,
        );
      }
      return domains;
    }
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
    if (domain != null) this.domain = List<D>.from(domain);
    if (range != null) this.range = List<R>.from(range);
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
  void _niceDomain() {
    if (!nice || breaks != null) return;
    domain = niceTickMethod
        .ticks(domainToTickValue(domain.first), domainToTickValue(domain.last), tickCount, getTickOption())
        .map(tickValueToDomain)
        .toList();
  }

  ScaleTransform chooseClamp(ScaleTransform transform) {
    final d = domain.map((value) => transform(value)).map(asNum).toList();
    final n = math.min(d.length, range.length);
    return clamp ? (x) => ScaleUtils.createClamp(d[0], d[n - 1])(asNum(x)) : (x) => x;
  }

  @override
  void rebuild() {
    _niceDomain();
    final transforms = chooseTransforms();
    final transform = transforms[0];
    final untransform = transforms[1];
    _composeOutput(transform, chooseClamp(transform));
    _composeInput(transform, untransform, chooseClamp(untransform));
  }

  void _composeOutput(ScaleTransform transform, ScaleTransform clampFn) {
    final piecewise = _choosePiecewise(
      domain.map((value) => transform(value)).map(asNum).toList(),
      range,
      interpolate,
      round,
    );
    output = ScaleUtils.compose(piecewise, clampFn, transform);
  }

  void _composeInput(ScaleTransform transform, ScaleTransform untransform, ScaleTransform clampFn) {
    final piecewise = _choosePiecewise(
      range.map(asNum).toList(),
      domain.map((value) => transform(value)).map(asNum).toList(),
      ScaleUtils.createInterpolateValue,
      false,
    );
    input = ScaleUtils.compose(untransform, clampFn, piecewise);
  }
}

/// 创建两端点的分段映射
ScaleTransform _createBiMap(
  List<num> domain,
  List<Object?> range,
  Object Function(num t) Function(Object a, Object b) createInterpolate,
) {
  final d0 = asNum(domain[0]);
  final d1 = asNum(domain[1]);
  final r0 = range[0];
  final r1 = range[1];

  late ScaleTransform normalize;
  late ScaleTransform interpolate;
  if (d0 < d1) {
    final normalizeFn = ScaleUtils.createNormalize(d0, d1);
    normalize = (x) => normalizeFn(asNum(x));
    final interpolateFn = createInterpolate(r0 as Object, r1 as Object);
    interpolate = (x) => interpolateFn(asNum(x));
  } else {
    final normalizeFn = ScaleUtils.createNormalize(d1, d0);
    normalize = (x) => normalizeFn(asNum(x));
    final interpolateFn = createInterpolate(r1 as Object, r0 as Object);
    interpolate = (x) => interpolateFn(asNum(x));
  }
  return ScaleUtils.compose(interpolate, normalize);
}

/// 创建多段 domain 和 range 的分段映射
ScaleTransform _createPolyMap(
  List<num> domain,
  List<Object?> range,
  Object Function(num t) Function(Object a, Object b) createInterpolate,
) {
  final len = math.min(domain.length, range.length) - 1;
  final reverse = asNum(domain[0]) > asNum(domain[len]);
  final ascendingDomain = reverse ? domain.reversed.toList() : domain;
  final ascendingRange = reverse ? range.reversed.toList() : range;
  final normalizeList = <ScaleTransform>[];
  final interpolateList = <ScaleTransform>[];
  for (var i = 0; i < len; i += 1) {
    final normalizeFn = ScaleUtils.createNormalize(asNum(ascendingDomain[i]), asNum(ascendingDomain[i + 1]));
    normalizeList.add((x) => normalizeFn(asNum(x)));
    final interpolateFn = createInterpolate(ascendingRange[i] as Object, ascendingRange[i + 1] as Object);
    interpolateList.add((x) => interpolateFn(asNum(x)));
  }
  return (x) {
    final i = ScaleUtils.bisect(ascendingDomain, asNum(x), 1, len, asNum) - 1;
    return ScaleUtils.compose(interpolateList[i], normalizeList[i])(x);
  };
}

/// 根据端点数量选择二段或多段映射
ScaleTransform _choosePiecewise(
  List<num> domain,
  List<Object?> range,
  Object Function(num t) Function(Object a, Object b) interpolate,
  bool shouldRound,
) {
  final n = math.min(domain.length, range.length);
  final createPiecewise = n > 2 ? _createPolyMap : _createBiMap;
  final createInterpolate = shouldRound ? ScaleUtils.createInterpolateValue : interpolate;
  return createPiecewise(domain, range, createInterpolate);
}

/// 生成线性友好 tick 值
List<double> _linearNiceValues(
  num minValue,
  num maxValue, {
  required int splitCount,
  double? minInterval,
  double? maxInterval,
  double? interval,
}) {
  double min = minValue.toDouble();
  double max = maxValue.toDouble();
  if (min > max) {
    final t = min;
    min = max;
    max = t;
  }

  if (interval != null) {
    return _linearRange(min, max, interval);
  }

  if (maxInterval != null && minInterval != null && minInterval > maxInterval) {
    final t = minInterval;
    minInterval = maxInterval;
    maxInterval = t;
  }

  if (min == max) {
    final offset = _singleValueOffset(max);
    min -= offset;
    max += offset;
  }

  final targetSplitCount = splitCount > 0 ? splitCount : 5;
  var rawInterval = (max - min) / targetSplitCount;
  if (minInterval != null && rawInterval < minInterval) {
    rawInterval = minInterval;
  }
  if (maxInterval != null && rawInterval > maxInterval) {
    rawInterval = maxInterval;
  }

  var niceInterval = _niceInterval(rawInterval);
  if (minInterval != null && niceInterval < minInterval) {
    niceInterval = minInterval;
  }
  if (maxInterval != null && niceInterval > maxInterval) {
    niceInterval = maxInterval;
  }
  return _linearRange(min, max, niceInterval);
}

/// 按固定间隔生成线性 tick 列表
List<double> _linearRange(double min, double max, double interval) {
  if (interval <= 0 || !interval.isFinite) return const [];
  var niceMin = (min / interval).floorToDouble() * interval;
  var niceMax = (max / interval).ceilToDouble() * interval;
  if ((niceMin - min).abs() <= 1e-10) niceMin = min;
  if ((niceMax - max).abs() <= 1e-10) niceMax = max;
  if (niceMin == -0.0) niceMin = 0.0;
  if (niceMax == -0.0) niceMax = 0.0;
  if (niceMin == niceMax) {
    niceMax = niceMin + interval;
  }

  final list = <double>[];
  var current = niceMin;
  while (current <= niceMax + interval * 1e-10) {
    list.add(current == -0.0 ? 0.0 : current);
    current += interval;
  }
  return list;
}

/// 为单值 domain 计算扩展偏移量
double _singleValueOffset(double value) {
  final absValue = value.abs();
  if (absValue == 0) {
    return 1.0;
  }
  final exp = (math.log(absValue) / math.ln10).floorToDouble();
  return math.pow(10, exp).toDouble();
}

/// 将原始间隔调整为友好间隔
double _niceInterval(double rawInterval) {
  if (rawInterval <= 0) return 1.0;
  final exponent = (math.log(rawInterval) / math.ln10).floorToDouble();
  final fraction = rawInterval / math.pow(10, exponent);
  const niceFractions = [1, 2, 2.5, 5, 10];
  final niceFraction = niceFractions.firstWhere((f) => f >= fraction, orElse: () => niceFractions.last);
  return (niceFraction * math.pow(10, exponent)).toDouble();
}
