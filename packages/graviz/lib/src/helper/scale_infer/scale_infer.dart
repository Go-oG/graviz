import 'dart:ui';

import 'package:graviz/graviz.dart';

/// Scale 自动推断
final class ScaleInfer<V> {
  /// 根据收集到的值域、输出范围和可选的 [ScaleSpec] 推断 [dim] 的 Scale
  /// 位置维度委托给 [PositionScaleInfer]，因为必须始终将源值映射到归一化的数值位置
  /// 非位置维度会先使用显式尺度类型，再根据 dim 语义、数据类型和范围值类型推断默认尺度
  Scale inferScale(
    Context context, {
    required DataType? dataType,
    required Mark mark,
    required Dim dim,
    required UniqueList<Object> domains,
    required List<V> ranges,
    ScaleSpec? spec,
    bool rangesResolved = false,
  }) {
    if (dim.isPosDim) {
      return PositionScaleInfer.inferScale(context, mark, dim, domains, spec);
    }

    if (dim == Dim.style || dim == Dim.color) {
      return ColorScaleInfer().inferScale(
        context,
        dataType: dataType,
        dim: dim,
        domains: domains,
        ranges: ranges,
        spec: spec,
        rangesResolved: rangesResolved,
      );
    }

    spec ??= const ScaleSpec();
    final source = spec.domains.isNotEmpty ? spec.domains : domains;
    final stats = InferUtil.inspectDomains(source);
    if (stats.isEmpty) {
      throw ArgumentError('domains can not be empty');
    }

    final rawSpecRanges = !rangesResolved && spec.ranges.isNotEmpty ? spec.ranges : null;
    if (rawSpecRanges != null) {
      ranges = _tryCastRanges(rawSpecRanges) ?? ranges;
    }

    if (ranges.isEmpty) {
      throw ArgumentError('ranges can not be empty');
    }

    final effectiveDataType = (spec.domains.isNotEmpty || dataType == null) ? stats.dataType : dataType;
    final explicitType = spec.type;
    if (explicitType != null) {
      final scale = _tryBuildExplicitScale(
        type: explicitType,
        dataType: effectiveDataType,
        mark: mark,
        dim: dim,
        source: source,
        stats: stats,
        ranges: ranges,
        rawSpecRanges: rawSpecRanges,
        spec: spec,
      );
      if (scale != null) {
        return scale;
      }
    }

    // 单 range：常量映射（O(1) range 列表，且对未出现在 domain 中的值同样返回常量）
    if (ranges.length == 1) {
      return _buildConstantScale(_materializeDomains(source, spec), ranges.first);
    }

    // 典型离散视觉/分组通道，忽略数据类型按分类维度处理
    if (!dim.isNumType) {
      final resolvedDomains = _materializeDomains(source, spec);
      return OrdinalScale<Object, V>(
        domain: resolvedDomains,
        range: InferUtil.fitDiscreteRanges(resolvedDomains.length, ranges),
      );
    }

    // 数值通道：连续数据 -> 连续 scale；离散数据或无法连续插值 -> Ordinal
    if (effectiveDataType.isContinue) {
      final scale = _tryInferContinuousScale(
        dataType: effectiveDataType,
        source: source,
        stats: stats,
        ranges: ranges,
        spec: spec,
        scaleType: explicitType == ScaleType.log ? ScaleType.linear : null,
      );
      if (scale != null) {
        return scale;
      }
    }
    final resolvedDomains = _materializeDomains(source, spec);
    return OrdinalScale<Object, V>(
      domain: resolvedDomains,
      range: InferUtil.fitDiscreteRanges(resolvedDomains.length, ranges),
    );
  }

  Scale? _tryInferContinuousScale({
    required DataType dataType,
    required Iterable<Object> source,
    required DomainStats stats,
    required List<V> ranges,
    required ScaleSpec spec,
    ScaleType? scaleType,
  }) {
    try {
      return _inferContinuousScale(
        dataType: dataType,
        source: source,
        stats: stats,
        ranges: ranges,
        spec: spec,
        scaleType: scaleType,
      );
    } catch (e, s) {
      logW(e, s);
      return null;
    }
  }

  /// 为非位置维度推断连续视觉尺度
  /// 数值和时间值域通过单遍极值归一化为 double，再映射到插值的两点范围或分段范围
  Scale? _inferContinuousScale({
    required DataType dataType,
    required Iterable<Object> source,
    required DomainStats stats,
    required List<V> ranges,
    required ScaleSpec spec,
    ScaleType? scaleType,
  }) {
    if (ranges.length < 2 || !_canInterpolate(ranges)) {
      return null;
    }

    final domainRange = InferUtil.tryContinuousRangeFromStats(stats, dataType, start0: false);
    if (domainRange == null) {
      return null;
    }

    final resolvedScaleType = scaleType ?? InferUtil.adjustContinuousScaleType(spec.type);
    if (resolvedScaleType == ScaleType.log && !InferUtil.isValidLogBounds(domainRange.start, domainRange.end)) {
      return null;
    }
    final exponent = adjustPowerExponent(spec.base);
    final reverse = InferUtil.shouldReverseSortedDomain(spec);
    final effectiveRanges = reverse ? ranges.reversed.toList(growable: false) : ranges;

    if (effectiveRanges.length == 2) {
      return InterpolatedScale<V>(
        domainMin: domainRange.start,
        domainMax: domainRange.end,
        rangeMin: effectiveRanges.first,
        rangeMax: effectiveRanges.last,
        lerp: _inferLerp(),
        scaleType: resolvedScaleType,
        exponent: exponent,
      );
    }

    final stops = _resolveContinuousStops(
      explicitStops: spec.stops,
      rangeLength: effectiveRanges.length,
      domainRange: domainRange,
      source: source,
      spec: spec,
      reverse: reverse,
    );

    return PiecewiseScale<V>(
      domainMin: domainRange.start,
      domainMax: domainRange.end,
      ranges: effectiveRanges,
      stops: stops,
      lerp: _inferLerp(),
      scaleType: resolvedScaleType,
      exponent: exponent,
    );
  }

  /// 在用户显式设置 [ScaleSpec.type] 时构建尺度
  /// 当请求的类型不适合当前值域或范围时返回 null，让调用方继续自动推断
  Scale? _tryBuildExplicitScale({
    required ScaleType type,
    required DataType dataType,
    required Mark mark,
    required Dim dim,
    required Iterable<Object> source,
    required DomainStats stats,
    required List<V> ranges,
    required List<Object>? rawSpecRanges,
    required ScaleSpec spec,
  }) {
    try {
      return _buildExplicitScale(
        type: type,
        dataType: dataType,
        mark: mark,
        dim: dim,
        source: source,
        stats: stats,
        ranges: ranges,
        rawSpecRanges: rawSpecRanges,
        spec: spec,
      );
    } catch (e, s) {
      logW(e, s);
      return null;
    }
  }

  /// 根据已经校验的显式配置构建尺度
  Scale? _buildExplicitScale({
    required ScaleType type,
    required DataType dataType,
    required Mark mark,
    required Dim dim,
    required Iterable<Object> source,
    required DomainStats stats,
    required List<V> ranges,
    required List<Object>? rawSpecRanges,
    required ScaleSpec spec,
  }) {
    switch (type) {
      case ScaleType.identity:
        final resolvedDomains = _materializeDomains(source, spec);
        return Identity<Object, Object>(domain: resolvedDomains, range: resolvedDomains);

      case ScaleType.band:
        final numericRange = _tryNumericRangeBounds(ranges);
        if (numericRange == null) {
          return null;
        }
        return BandScale<Object>(
          domain: _materializeDomains(source, spec),
          range: [numericRange.start, numericRange.end],
          paddingInner: spec.innerPadding,
          paddingOuter: spec.outerPadding,
          labelAlign: spec.labelAlign ?? LabelAlign.center,
          axisMode: spec.bandAxisMode,
        );

      case ScaleType.time:
        final minTime = stats.minTime;
        final maxTime = stats.maxTime;
        final numericRange = _tryNumericRangeBounds(ranges);
        if (minTime == null || maxTime == null || numericRange == null) {
          return null;
        }
        final timeRange = InferUtil.normalizeTimeBounds(minTime, maxTime, spec);
        final orderedDomain = InferUtil.sortRangeIfNeed(timeRange.start, timeRange.end, spec);
        return TimeScale(
          startTime: orderedDomain.first,
          endTime: orderedDomain.last,
          range: [numericRange.start, numericRange.end],
          timeUnit: timeRange.unit,
          outPadding: spec.outerPadding,
          labelAlign: spec.labelAlign ?? LabelAlign.start,
        );

      case ScaleType.ordinal:
        final resolvedDomains = _materializeDomains(source, spec);
        return OrdinalScale<Object, V>(
          domain: resolvedDomains,
          range: InferUtil.fitDiscreteRanges(resolvedDomains.length, ranges),
        );

      case ScaleType.quantile:
        final numericDomains = InferUtil.tryExtractStrictNumericValues(source);
        if (numericDomains == null) {
          return null;
        }
        final effectiveRanges = InferUtil.shouldReverseSortedDomain(spec)
            ? ranges.reversed.toList(growable: false)
            : ranges;
        return QuantileScale<V>(domain: numericDomains, range: effectiveRanges);

      case ScaleType.threshold:
        final numericDomains = InferUtil.tryExtractStrictNumericValues(source);
        if (numericDomains == null || ranges.length != numericDomains.length + 1) {
          return null;
        }
        numericDomains.sort();
        final effectiveRanges = InferUtil.shouldReverseSortedDomain(spec)
            ? ranges.reversed.toList(growable: false)
            : ranges;
        return ThresholdScale<V>(domain: numericDomains, range: effectiveRanges);

      case ScaleType.color:
        return ColorScaleInfer().buildExplicitColorScale(
          dataType: dataType,
          domains: _materializeDomains(source, spec),
          ranges: rawSpecRanges ?? ranges,
          spec: spec,
        );

      case ScaleType.linear:
      case ScaleType.log:
      case ScaleType.power:
      case ScaleType.diverging:
      case ScaleType.interpolated:
      case ScaleType.sequential:
        if (!dataType.isContinue) {
          return null;
        }
        return _inferContinuousScale(
          dataType: dataType,
          source: source,
          stats: stats,
          ranges: ranges,
          spec: spec,
        );

      case ScaleType.point:
        final numericRange = _tryNumericRangeBounds(ranges);
        if (numericRange == null) {
          return null;
        }
        return PointScale<Object>(
          domain: _materializeDomains(source, spec),
          range: [numericRange.start, numericRange.end],
          padding: spec.outerPadding,
          labelAlign: spec.labelAlign ?? LabelAlign.center,
          axisMode: spec.bandAxisMode,
        );

      case ScaleType.constant:
        return _buildConstantScale(_materializeDomains(source, spec), ranges.first);

      case ScaleType.quantize:
        if (!dataType.isNumber) {
          return null;
        }
        final domainRange = InferUtil.tryContinuousRangeFromStats(stats, DataType.number, start0: false);
        if (domainRange == null) {
          return null;
        }
        final effectiveRanges = InferUtil.shouldReverseSortedDomain(spec)
            ? ranges.reversed.toList(growable: false)
            : ranges;
        return QuantizeScale<V>(
          domain: [domainRange.start, domainRange.end],
          range: effectiveRanges,
          nice: spec.nice,
          tickCount: spec.splitCount <= 0 ? 5 : spec.splitCount,
        );
    }
  }

  OrdinalScale<Object, V> _buildConstantScale(List<Object> domains, V constantValue) {
    return OrdinalScale<Object, V>(domain: domains, range: [constantValue], unknown: constantValue);
  }

  UniqueList<Object> _materializeDomains(Iterable<Object> source, ScaleSpec spec) {
    return InferUtil.resolveDomains(source, spec, sort: true);
  }

  DoubleRange? _tryNumericRangeBounds(List<V> ranges) {
    if (ranges.length < 2) {
      return null;
    }
    final first = ranges.first;
    final last = ranges.last;
    if (first is! num || last is! num) {
      return null;
    }
    final start = first.toDouble();
    final end = last.toDouble();
    if (!start.isFinite || !end.isFinite || start == end) {
      return null;
    }
    return DoubleRange(start, end);
  }

  List<double> _resolveContinuousStops({
    required List<double>? explicitStops,
    required int rangeLength,
    required Range<double> domainRange,
    required Iterable<Object> source,
    required ScaleSpec spec,
    required bool reverse,
  }) {
    if (explicitStops != null && explicitStops.isNotEmpty) {
      final adjusted = InferUtil.adjustStops(explicitStops, rangeLength);
      if (!reverse) {
        return adjusted;
      }
      return List<double>.generate(adjusted.length, (i) => 1.0 - adjusted[adjusted.length - 1 - i], growable: false);
    }
    if (spec.type == ScaleType.diverging && rangeLength == 3 && spec.domains.length == 3) {
      final values = InferUtil.tryExtractStrictNumericValues(source);
      if (values != null && values.length == 3) {
        final mid = values[1];
        if (mid > domainRange.start && mid < domainRange.end) {
          final t = ((mid - domainRange.start) / (domainRange.end - domainRange.start)).clamp(0.0, 1.0);
          return reverse ? [0.0, 1.0 - t, 1.0] : [0.0, t, 1.0];
        }
      }
    }
    return InferUtil.adjustStops(null, rangeLength);
  }

  List<V>? _tryCastRanges(List<Object> values) {
    final result = <V>[];
    for (final value in values) {
      if (value is V) {
        result.add(value as V);
      } else if (V == double && value is int) {
        result.add(value.toDouble() as V);
      } else {
        return null;
      }
    }
    return result;
  }

  bool _canInterpolate(List<V> ranges) {
    if (V == double || V == num || V == int) {
      return true;
    }
    final first = ranges.first;
    if (first is num ||
        first is Duration ||
        first is Offset ||
        first is Size ||
        first is Rect ||
        first is Color ||
        first is Lerpable) {
      return true;
    }
    return lerpDynamic<V>(first, ranges.last, 0.5) != null;
  }

  ValueLerp<V> _inferLerp() {
    // Web 中不能通过 is int 判断浮点范围是否需要取整
    if (V == double || V == num) {
      return (a, b, t) => lerpNum(a as num, b as num, t) as V;
    }
    return (a, b, t) => lerpDynamic(a, b, t) as V;
  }

  /// 根据时间范围和期望分割数推断合适的时间单位
  static TimeUnit inferTimeUnit(DateTime start, DateTime end, ScaleSpec spec) =>
      InferUtil.inferTimeUnit(start, end, spec);
}
