import 'package:collection/collection.dart';
import 'package:graviz/graviz.dart';

/// 位置通道 Scale 自动推断
final class PositionScaleInfer {
  static const double _defaultDomainExtension = 10.0;
  static const double _defaultLogBase = 10.0;
  static const int _defaultSplitCount = 5;
  static const double _maxOuterPadding = 0.49;

  static Scale inferScale(
    Context context,
    Mark? mark,
    Dim dim,
    UniqueList<Object> domains,
    ScaleSpec? spec, {
    bool includeData = false,
  }) {
    spec ??= _defaultScaleSpec(context, mark, dim);

    // 保留原配置与刻度策略，合并变换后的实际端点（包括堆叠累计值）。
    final rawSource = spec.domains.isEmpty
        ? domains
        : includeData
        ? spec.domains.followedBy(domains.whereType<num>())
        : spec.domains;
    var stats = InferUtil.inspectDomains(rawSource);
    Iterable<Object> source = rawSource;
    if (stats.isEmpty) {
      source = _defaultEmptyDomains(spec);
      stats = InferUtil.inspectDomains(source);
    }

    final dataType = stats.dataType;
    final type = _inferScaleType(stats, spec);
    final explicitRange = _explicitRange(spec);

    if (type == ScaleType.point) {
      return _buildPointScale(_materializeCategoryDomains(source, spec), spec, explicitRange);
    }

    if (type == ScaleType.band || type == ScaleType.ordinal) {
      return _buildBandScale(_materializeCategoryDomains(source, spec), spec, explicitRange);
    }

    if (type == ScaleType.identity) {
      final identityScale = _tryBuildIdentityScale(source, stats, spec);
      if (identityScale != null) {
        return identityScale;
      }
      return _buildBandScale(_materializeCategoryDomains(source, spec), spec, explicitRange);
    }

    if (type == ScaleType.quantile || type == ScaleType.quantize || type == ScaleType.threshold) {
      final binnedScale = _tryBuildBinnedScale(type, source, stats, spec);
      if (binnedScale != null) {
        return binnedScale;
      }
      return _buildBandScale(_materializeCategoryDomains(source, spec), spec, explicitRange);
    }

    if (type == ScaleType.time) {
      final timeScale = _tryBuildTimeScale(stats, spec, _continuousRange(spec, explicitRange));
      if (timeScale != null) {
        return timeScale;
      }
    }

    if (dataType == DataType.number) {
      final start0 =
          spec.start0 && _defaultStart0For(markType: mark?.markType ?? MarkType.interval, dim: dim, dataType: dataType);
      final continuousRange = _continuousRange(spec, explicitRange);
      final splitCount = spec.splitCount <= 0 ? _defaultSplitCount : spec.splitCount;

      // 对数尺度
      if (type == ScaleType.log) {
        final logScale = _tryBuildLogScale(stats, spec, continuousRange, splitCount);
        if (logScale != null) {
          return logScale;
        }
      }

      // 数值极值（单遍统计，过滤非有限数，避免全量拷贝和排序）
      final hasFiniteNum = stats.finiteNumberCount > 0;
      final rawMin = hasFiniteNum ? stats.minNum : 0.0;
      final rawMax = hasFiniteNum ? stats.maxNum : _defaultDomainExtension;
      final bounds = InferUtil.normalizeNumberBounds(rawMin, rawMax, start0: start0);

      // 幂尺度
      if (type == ScaleType.power) {
        return _buildPowScale(bounds, spec, continuousRange, splitCount, start0: start0);
      }

      // 线性 / 常量 / 序列 / 发散尺度
      return _buildLinearLikeScale(
        type: type,
        bounds: bounds,
        spec: spec,
        continuousRange: continuousRange,
        splitCount: splitCount,
        start0: start0,
      );
    }

    if (dataType == DataType.time) {
      return _tryBuildTimeScale(stats, spec, _continuousRange(spec, explicitRange)) ??
          _buildBandScale(_materializeCategoryDomains(source, spec), spec, explicitRange);
    }

    return _buildBandScale(_materializeCategoryDomains(source, spec), spec, explicitRange);
  }

  static Scale? _tryBuildLogScale(
    DomainStats stats,
    ScaleSpec spec,
    Range<double> range,
    int splitCount,
  ) {
    final rawBase = spec.base;
    final base = (rawBase == null || !rawBase.isFinite || rawBase <= 1) ? _defaultLogBase : rawBase;
    if (stats.positiveFiniteNumberCount == 0) {
      logW('log scale requires positive domain values, fallback to linear scale');
      return null;
    }
    if (stats.positiveFiniteNumberCount != stats.finiteNumberCount) {
      logW('log scale ignores non-positive domain values');
    }

    var minV = stats.minPositiveNum;
    var maxV = stats.maxPositiveNum;
    if (minV == maxV) {
      maxV = minV * base;
    }
    if (spec.nice) {
      final tickResult = LogNice.nice(
        minV,
        maxV,
        base: base,
        splitCount: splitCount,
        includeMinor: true,
        startAtPower: false,
      );
      minV = tickResult.minValue;
      maxV = tickResult.maxValue;
    }
    final domain = InferUtil.sortRangeIfNeed(minV, maxV, spec);
    return LogScale(
      domain: domain,
      tickCount: splitCount,
      tickMethod: _tickMethod(spec) ?? TickMethods.d3Log,
      base: base,
      range: [range.start, range.end],
    );
  }

  static PowScale _buildPowScale(
    Range<double> bounds,
    ScaleSpec spec,
    Range<double> range,
    int splitCount, {
    required bool start0,
  }) {
    final exponent = adjustPowerExponent(spec.base);
    var domainMin = bounds.start;
    var domainMax = bounds.end;

    if (spec.nice) {
      final tickResult = PowNice.nice(
        domainMin,
        domainMax,
        exponent: exponent,
        splitCount: splitCount,
        minInterval: _validPositiveFinite(spec.minInterval, 'minInterval'),
        maxInterval: _validPositiveFinite(spec.maxInterval, 'maxInterval'),
        interval: _validPositiveFinite(spec.interval, 'interval'),
        forceSplitNumber: false,
        start0: start0,
        clampToZeroWhenPositive: false,
      );
      domainMin = tickResult.minValue;
      domainMax = tickResult.maxValue;
    }

    final domain = InferUtil.sortRangeIfNeed(domainMin, domainMax, spec);
    return PowScale(
      domain: domain,
      tickCount: splitCount,
      tickMethod: _tickMethod(spec) ?? TickMethods.d3Ticks,
      exponent: exponent,
      range: [range.start, range.end],
    );
  }

  static Scale _buildLinearLikeScale({
    required ScaleType type,
    required Range<double> bounds,
    required ScaleSpec spec,
    required Range<double> continuousRange,
    required int splitCount,
    required bool start0,
  }) {
    var startV = bounds.start;
    var maxV = bounds.end;

    if (spec.nice) {
      final nice = LinearNice.nice(
        startV,
        maxV,
        splitCount: splitCount,
        minInterval: _validPositiveFinite(spec.minInterval, 'minInterval'),
        maxInterval: _validPositiveFinite(spec.maxInterval, 'maxInterval'),
        interval: _validPositiveFinite(spec.interval, 'interval'),
        start0: start0,
      );
      startV = nice.minValue;
      maxV = nice.maxValue;
    }

    final domain = InferUtil.sortRangeIfNeed(startV, maxV, spec);
    final range = [continuousRange.start, continuousRange.end];
    final tickMethod = _tickMethod(spec) ?? TickMethods.d3Ticks;

    if (type == ScaleType.constant) {
      final constantRange = _explicitConstantRange(spec) ?? range;
      return ConstantScale(
        domain: domain,
        range: constantRange,
        tickCount: splitCount,
        tickMethod: tickMethod,
      );
    }
    if (type == ScaleType.sequential) {
      return SequentialScale(
        domain: domain,
        tickCount: splitCount,
        tickMethod: tickMethod,
        interpolator: (t) => range.first + (range.last - range.first) * t,
      );
    }
    if (type == ScaleType.diverging) {
      final pivot = _resolveDivergingPivot(startV, maxV, spec) ?? ((domain.first + domain.last) / 2);
      return DivergingScale(
        domain: [domain.first, pivot, domain.last],
        tickCount: splitCount,
        tickMethod: tickMethod,
        interpolator: (t) => range.first + (range.last - range.first) * t,
      );
    }
    return LinearScale(
      domain: domain,
      range: range,
      tickCount: splitCount,
      tickMethod: tickMethod,
    );
  }

  static double? _resolveDivergingPivot(double minV, double maxV, ScaleSpec spec) {
    if (spec.domains.length != 3) {
      return null;
    }
    final values = InferUtil.tryExtractStrictNumericValues(spec.domains, allowDateTime: false);
    if (values == null || values.length != 3) {
      return null;
    }
    final mid = values[1];
    if (mid > minV && mid < maxV) {
      return mid;
    }
    return null;
  }

  static Scale? _tryBuildIdentityScale(Iterable<Object> source, DomainStats stats, ScaleSpec spec) {
    if (!stats.isStrictNumeric) {
      return null;
    }
    final numericDomains = InferUtil.tryExtractStrictNumericValues(source, allowDateTime: false);
    if (numericDomains == null) {
      return null;
    }
    if (spec.sortDomain) {
      numericDomains.sort(spec.reverseDomain ? (a, b) => b.compareTo(a) : null);
    }
    return Identity<num, num>(
      domain: numericDomains,
      range: numericDomains,
      tickCount: spec.splitCount <= 0 ? _defaultSplitCount : spec.splitCount,
      tickMethod: _tickMethod(spec) ?? TickMethods.wilkinsonExtended,
    );
  }

  static Scale? _tryBuildBinnedScale(ScaleType type, Iterable<Object> source, DomainStats stats, ScaleSpec spec) {
    final numericRanges = _explicitNumericRangeList(spec);
    if (numericRanges == null || numericRanges.length < 2) {
      return null;
    }
    final reverse = InferUtil.shouldReverseSortedDomain(spec);
    final effectiveRanges = reverse ? numericRanges.reversed.toList(growable: false) : numericRanges;

    if (type == ScaleType.quantile) {
      final numericDomains = InferUtil.tryExtractStrictNumericValues(source, allowDateTime: false);
      if (numericDomains == null) {
        return null;
      }
      return QuantileScale<double>(
        domain: numericDomains,
        range: effectiveRanges,
        tickCount: spec.splitCount <= 0 ? _defaultSplitCount : spec.splitCount,
        tickMethod: _tickMethod(spec) ?? TickMethods.wilkinsonExtended,
      );
    }

    if (type == ScaleType.quantize) {
      if (!stats.isStrictNumeric) {
        return null;
      }
      final bounds = InferUtil.normalizeNumberBounds(stats.minNum, stats.maxNum, start0: false);
      return QuantizeScale<double>(
        domain: [bounds.start, bounds.end],
        range: effectiveRanges,
        nice: spec.nice,
        tickCount: spec.splitCount <= 0 ? _defaultSplitCount : spec.splitCount,
        tickMethod: _tickMethod(spec) ?? TickMethods.wilkinsonExtended,
      );
    }

    if (type == ScaleType.threshold) {
      final numericDomains = InferUtil.tryExtractStrictNumericValues(source, allowDateTime: false);
      if (numericDomains == null || effectiveRanges.length != numericDomains.length + 1) {
        return null;
      }
      numericDomains.sort();
      return ThresholdScale<double>(
        domain: numericDomains,
        range: effectiveRanges,
        tickMethod: _tickMethod(spec) ?? TickMethods.wilkinsonExtended,
      );
    }
    return null;
  }

  static ScaleSpec _defaultScaleSpec(Context context, Mark? mark, Dim dim) {
    if (mark == null) {
      return const ScaleSpec();
    }
    final coord =
        context.compositionRuntime.markCoordMap[mark] ??
        context.option.coord.firstWhereOrNull((e) => e.id == mark.coordId);
    if (coord != null) {
      final type = coord.type;
      if (type.isHelix || type.isCustom || type.isCalendar || type.isPolar || type.isTheta) {
        return const ScaleSpec(nice: false);
      }
    }
    return const ScaleSpec();
  }

  static ScaleType _inferScaleType(DomainStats stats, ScaleSpec spec) {
    final type = spec.type;
    if (type == ScaleType.color) {
      return ScaleType.linear;
    }
    if (type != null) {
      return type;
    }

    if (stats.hasOrdinalValue || stats.dataType == DataType.other) {
      return ScaleType.band;
    }
    if (stats.hasDateTime || stats.dataType.isTime) {
      return ScaleType.time;
    }
    return ScaleType.linear;
  }

  /// 分类位置尺度始终需要去重后的非空值域，并按配置排序
  static List<Object> _materializeCategoryDomains(Iterable<Object> source, ScaleSpec spec) {
    final resolved = InferUtil.resolveDomains(source, spec, sort: true);
    if (resolved.isNotEmpty) {
      return resolved;
    }
    return const [0];
  }

  static Range<double> _continuousRange(ScaleSpec spec, DoubleRange? explicitRange) {
    if (explicitRange != null) {
      return explicitRange;
    }
    final padding = spec.outerPadding.isFinite ? spec.outerPadding.clamp(0.0, _maxOuterPadding) : 0.0;
    return Range(padding, 1 - padding);
  }

  static Range<double> _discreteRange(ScaleSpec spec, DoubleRange? explicitRange) {
    if (explicitRange != null) {
      return explicitRange;
    }
    return const Range<double>(0, 1);
  }

  /// 位置通道只能使用有限数值 range，显式 ScaleSpec.ranges 优先
  static DoubleRange? _explicitRange(ScaleSpec spec) {
    if (spec.ranges.length < 2) {
      return null;
    }
    final start = spec.ranges.firstOrNull;
    final end = spec.ranges.lastOrNull;
    if (start is! num || end is! num) {
      return null;
    }
    final s = start.toDouble();
    final e = end.toDouble();
    if (!s.isFinite || !e.isFinite || s == e) {
      return null;
    }
    return DoubleRange(s, e);
  }

  static List<double>? _explicitConstantRange(ScaleSpec spec) {
    if (spec.ranges.isEmpty) {
      return null;
    }
    final first = spec.ranges.first;
    if (first is! num) {
      return null;
    }
    final value = first.toDouble();
    if (!value.isFinite) {
      return null;
    }
    return [value];
  }

  static List<double>? _explicitNumericRangeList(ScaleSpec spec) {
    if (spec.ranges.isEmpty) {
      return null;
    }
    final result = <double>[];
    for (final value in spec.ranges) {
      if (value is! num) {
        return null;
      }
      final d = value.toDouble();
      if (!d.isFinite) {
        return null;
      }
      result.add(d);
    }
    return result;
  }

  static BandScale _buildBandScale(Iterable<Object> domains, ScaleSpec spec, DoubleRange? explicitRange) {
    final bandRange = _discreteRange(spec, explicitRange);
    return BandScale(
      domain: domains,
      range: [bandRange.start, bandRange.end],
      paddingOuter: spec.outerPadding,
      paddingInner: spec.innerPadding,
      labelAlign: spec.labelAlign ?? LabelAlign.center,
      axisMode: spec.bandAxisMode,
    );
  }

  static PointScale _buildPointScale(Iterable<Object> domains, ScaleSpec spec, DoubleRange? explicitRange) {
    final pointRange = _discreteRange(spec, explicitRange);
    return PointScale(
      domain: domains,
      range: [pointRange.start, pointRange.end],
      padding: spec.outerPadding,
      labelAlign: spec.labelAlign ?? LabelAlign.center,
      axisMode: spec.bandAxisMode,
    );
  }

  /// 尝试根据 DateTime 极值构建时间位置尺度
  static TimeScale? _tryBuildTimeScale(DomainStats stats, ScaleSpec spec, Range<double> range) {
    final minTime = stats.minTime;
    final maxTime = stats.maxTime;
    if (minTime == null || maxTime == null) {
      return null;
    }
    final timeRange = InferUtil.normalizeTimeBounds(minTime, maxTime, spec);
    final domain = InferUtil.sortRangeIfNeed(timeRange.start, timeRange.end, spec);
    return TimeScale(
      startTime: domain.first,
      endTime: domain.last,
      timeUnit: timeRange.unit,
      range: [range.start, range.end],
      outPadding: spec.outerPadding,
      labelAlign: spec.labelAlign ?? LabelAlign.start,
      tickMethod: _tickMethod(spec) ?? const D3TimeTickMethod(),
    );
  }

  static double? _validPositiveFinite(double? value, String name) {
    if (value == null) {
      return null;
    }
    if (!value.isFinite || value <= 0) {
      logW('ignore invalid $name: $value');
      return null;
    }
    return value;
  }

  /// 获取位置轴 TickMethod
  static TickMethod? _tickMethod(ScaleSpec spec) => spec.tickMethod;

  /// 判断自动推断的数值尺度是否应包含 0
  static bool _defaultStart0For({required MarkType markType, required Dim dim, required DataType dataType}) {
    if (!dataType.isNumber) {
      return false;
    }
    if (markType == MarkType.area) {
      return dim.isYPos;
    }
    if (dim.isPosDim) {
      return markType.baseLineBegin0;
    }
    return false;
  }

  /// 无数据时提供默认可用值域，避免位置轴构建阶段抛错
  static List<Object> _defaultEmptyDomains(ScaleSpec spec) {
    final type = spec.type;
    switch (type) {
      case null:
      case ScaleType.linear:
      case ScaleType.color:
        return const [0, 100];
      case ScaleType.log:
        return const [0.00001, 10000];
      case ScaleType.power:
        return const [0, 1024];
      case ScaleType.time:
        final start = DateTime.fromMillisecondsSinceEpoch(0);
        final timeUnit = InferUtil.inferTimeUnit(start, start, spec);
        return [start, start.plus(1, timeUnit)];
      case ScaleType.point:
      case ScaleType.band:
      case ScaleType.ordinal:
      case ScaleType.quantile:
      case ScaleType.quantize:
      case ScaleType.threshold:
      case ScaleType.identity:
        return const [0];
      case ScaleType.diverging:
        return const [-1, 0, 1];
      case ScaleType.constant:
      case ScaleType.interpolated:
      case ScaleType.sequential:
        return const [0, 1];
    }
  }
}
