import 'dart:math' as math;

import 'package:d_util/d_util.dart' hide asNum;
import 'package:graviz_scale/graviz_scale.dart';

/// 基础线性连续尺度
class LinearScale extends ContinuousScale<num, num> {
  List<num>? _breakSourceDomain;
  List<num>? _breakSourceRange;
  List<BreakOptions>? _breakSourceBreaks;
  TickMethod? _breakSourceTickMethod;

  LinearScale({
    super.domain = const [0.0, 1.0],
    super.range = const [0.0, 1.0],
    super.unknown,
    super.nice = false,
    super.clamp = false,
    super.round = false,
    super.interpolate = ScaleUtils.createInterpolateValue,
    super.tickCount = 5,
    super.tickMethod = TickMethods.d3Ticks,
    super.niceTickMethod = TickMethods.d3LinearNice,
    super.breaks,
  }) {
    if (breaks != null && breaks!.isNotEmpty) {
      _breakSourceDomain = List<num>.from(domain);
      _breakSourceRange = List<num>.from(range);
      _breakSourceBreaks = List<BreakOptions>.from(breaks!);
      _breakSourceTickMethod = tickMethod;
      _applyBreaks();
    }
  }

  /// 应用断轴配置并重建映射
  void _applyBreaks() {
    final transformed = _transformBreaks();
    domain = transformed['domain'] as List<num>;
    range = List<num>.from(transformed['range'] as List<num>);
    breaks = transformed['breaks'] as List<BreakOptions>;
    tickMethod = _DomainTickMethod(domain);
    super.rebuild();
  }

  /// 将断轴配置转换成新的 domain、range 和 breaks
  Map<String, Object> _transformBreaks() {
    final sourceDomain = _breakSourceDomain ?? domain;
    final sourceBreaks = _breakSourceBreaks ?? breaks ?? [];
    final domainMax = sourceDomain.map(asNum).reduce(math.max);
    final filtered = sourceBreaks.where((b) => b.end < domainMax).toList();
    final result = _transformDomain(filtered, sourceDomain, _breakSourceRange ?? range);
    return {'domain': result[0], 'range': result[1], 'breaks': filtered};
  }

  /// 根据断轴配置转换 domain 和 range
  List<List<num>> _transformDomain(List<BreakOptions> sortedBreaks, List<num> sourceDomain, List<num> sourceRange) {
    const rangeLimit = [0.2, 0.8];
    checkArgs(sourceDomain.length >= 2, 'domain length must >= 2');
    checkArgs(sourceRange.length >= 2, 'range length must >= 2');
    final domainNums = sourceDomain.map(asNum).toList();
    final minValue = domainNums.reduce(math.min);
    var maxValue = domainNums.reduce(math.max);
    var niceDomainMin = minValue;
    var niceDomainMax = maxValue;
    if (nice && sortedBreaks.length < 2) {
      final niceDomain = niceTickMethod.ticks(minValue, maxValue, tickCount).map(asNum).toList();
      niceDomainMin = niceDomain.first;
      niceDomainMax = niceDomain.last;
    }
    final domainMin = math.min(niceDomainMin, minValue);
    var domainMax = math.max(niceDomainMax, maxValue);
    sortedBreaks = sortedBreaks.where((b) => b.end < domainMax).toList()..sort((a, b) => a.start.compareTo(b.start));
    final breaksDomain = TickMethods.d3Ticks.ticks(
      domainMin,
      domainMax,
      tickCount,
      D3LinearTickOptions(breaks: sortedBreaks),
    );
    if (breaksDomain.isEmpty) {
      return [
        [domainMin, domainMax],
        [asNum(sourceRange.first), asNum(sourceRange.last)],
      ];
    }
    if (breaksDomain.last < domainMax) {
      final nicest = TickMethods.d3LinearNice.ticks(0, domainMax - breaksDomain.last, 3);
      breaksDomain.add(breaksDomain.last + nicest.last);
      domainMax = breaksDomain.last;
    }
    final r0 = asNum(sourceRange.first);
    final r1 = asNum(sourceRange.last);
    final diffDomain = domainMax - domainMin;
    final diffRange = (r1 - r0).abs();
    final reverse = r0 > r1;
    final breaksRange = breaksDomain.map((d) {
      final ratio = (d - domainMin) / diffDomain;
      return reverse ? r0 - ratio * diffRange : r0 + ratio * diffRange;
    }).toList();
    for (final b in sortedBreaks) {
      final startIndex = breaksDomain.indexOf(b.start);
      final endIndex = breaksDomain.indexOf(b.end);
      if (startIndex < 0 || endIndex < 0) continue;
      var value = (breaksRange[startIndex] + breaksRange[endIndex]) / 2;
      if (b.compress == 'start') value = breaksRange[startIndex];
      if (b.compress == 'end') value = breaksRange[endIndex];
      final halfSpan = b.gap * diffRange / 2;
      var startValue = reverse ? value + halfSpan : value - halfSpan;
      var endValue = reverse ? value - halfSpan : value + halfSpan;
      final minLimit = rangeLimit[0];
      final maxLimit = rangeLimit[1];
      if (startValue < minLimit) {
        endValue += minLimit - startValue;
        startValue = minLimit;
      }
      if (endValue > maxLimit) {
        startValue -= endValue - maxLimit;
        endValue = maxLimit;
      }
      if (startValue > maxLimit) {
        endValue -= startValue - maxLimit;
        startValue = maxLimit;
      }
      if (endValue < minLimit) {
        startValue += minLimit - endValue;
        endValue = minLimit;
      }
      breaksRange[startIndex] = startValue;
      breaksRange[endIndex] = endValue;
    }
    return _removeUnsortedValues(breaksDomain, breaksRange, reverse);
  }

  /// 删除断轴映射后顺序不合法的点
  List<List<num>> _removeUnsortedValues(List<num> breaksDomain, List<num> breaksRange, bool reverse) {
    var pre = double.negativeInfinity;
    final deleteIndices = <int>[];
    for (var i = 1; i < breaksRange.length; i += 1) {
      final current = breaksRange[i];
      final value = pre > 0 ? pre : current;
      if (pre > 0 && (reverse ? current > pre : current < pre)) {
        deleteIndices.add(i);
      } else {
        final diff = (value - breaksRange[i - 1]) * (reverse ? -1 : 1);
        if (diff < 0) {
          if (pre < 0) pre = breaksRange[i - 1].toDouble();
          deleteIndices.add(i);
        } else {
          pre = double.negativeInfinity;
        }
      }
    }
    for (final index in deleteIndices.reversed) {
      breaksDomain.removeAt(index);
      breaksRange.removeAt(index);
    }
    return [breaksDomain, breaksRange];
  }

  @override
  void update({
    List<num>? domain,
    List<num>? range,
    num? unknown,
    bool? nice,
    bool? clamp,
    bool? round,
    Object Function(num t) Function(Object a, Object b)? interpolate,
    int? tickCount,
    TickMethod? tickMethod,
    TickMethod? niceTickMethod,
    List<BreakOptions>? breaks,
  }) {
    if (unknown != null) this.unknown = unknown;
    if (nice != null) this.nice = nice;
    if (clamp != null) this.clamp = clamp;
    if (round != null) this.round = round;
    if (interpolate != null) this.interpolate = interpolate;
    if (tickCount != null) this.tickCount = tickCount;
    if (domain != null) _breakSourceDomain = List<num>.from(domain);
    if (range != null) _breakSourceRange = List<num>.from(range);
    if (tickMethod != null) _breakSourceTickMethod = tickMethod;
    if (niceTickMethod != null) this.niceTickMethod = niceTickMethod;

    _breakSourceDomain ??= List<num>.from(this.domain);
    _breakSourceRange ??= List<num>.from(this.range);
    _breakSourceTickMethod ??= this.tickMethod;
    if (breaks != null) {
      _breakSourceBreaks = List<BreakOptions>.from(breaks);
    }
    final nextBreaks = _breakSourceBreaks ?? this.breaks;
    if (nextBreaks != null && nextBreaks.isNotEmpty) {
      this.domain = List<num>.from(_breakSourceDomain!);
      this.range = List<num>.from(_breakSourceRange!);
      this.tickMethod = _breakSourceTickMethod!;
      this.breaks = List<BreakOptions>.from(nextBreaks);
      _applyBreaks();
      return;
    }
    this.domain = List<num>.from(_breakSourceDomain!);
    this.range = List<num>.from(_breakSourceRange!);
    this.tickMethod = _breakSourceTickMethod!;
    this.breaks = null;
    super.rebuild();
  }

  @override
  List<ScaleTransform> chooseTransforms() => [(x) => x, (x) => x];

  @override
  ScaleType get scaleType => ScaleType.linear;
}

class _DomainTickMethod implements TickMethod {
  final List<num> domain;

  const _DomainTickMethod(this.domain);

  @override
  List<num> ticks(num start, num stop, [int? count, TickOption? options]) {
    return List<num>.from(domain);
  }
}
