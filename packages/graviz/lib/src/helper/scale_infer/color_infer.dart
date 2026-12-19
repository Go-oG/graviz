import 'dart:ui' hide Gradient;

import 'package:flutter/painting.dart' show BoxShadow, Gradient;
import 'package:graviz/graviz.dart';

///颜色和样式通道 Scale 自动推断
///解析规则：
///1 range 必须整体是 Color 或整体是 PaintStyle，混合类型返回默认值
///2 优先处理显式 ScaleSpec.type（如 ordinal/quantile/quantize/threshold/constant/color/log/power 等）
///3 连续数据的 Color range 使用 ColorScale，未指定 colorInterpolator 时默认按 ranges 做 RGB 线性插值
///4 连续数据的 PaintStyle range 使用样式插值 Scale
///5 离散数据存在显式颜色插值器时按 domain 数量采样，否则 range 会按 domain 数量截断或循环补齐
///6 遇到空 domain、空 range 或无法解析的显式 range 时返回默认值
final class ColorScaleInfer {
  ///根据数据类型和显式配置选择连续颜色样式尺度或离散分类尺度
  Scale inferScale(
    Context context, {
    required DataType? dataType,
    required Dim dim,
    required List<Object> domains,
    required List<Object?> ranges,
    required ScaleSpec? spec,
    bool rangesResolved = false,
  }) {
    spec ??= const ScaleSpec();
    final source = spec.domains.isNotEmpty ? spec.domains : domains;
    final stats = InferUtil.inspectDomains(source);

    final resolvedRanges = rangesResolved ? _normalizeResolvedRanges(ranges) : _resolveRanges(ranges, spec);
    if (resolvedRanges == null || stats.isEmpty) {
      final fallbackDomains = stats.isEmpty ? const <Object>[0] : _materializeDomains(source, spec);
      return _defaultScale(context, fallbackDomains);
    }

    final effectiveDataType = (spec.domains.isNotEmpty || dataType == null) ? stats.dataType : dataType;
    final explicitType = spec.type;
    if (explicitType != null) {
      final explicitScale = _tryBuildExplicitScale(
        type: explicitType,
        dataType: effectiveDataType,
        source: source,
        stats: stats,
        ranges: resolvedRanges,
        spec: spec,
      );
      if (explicitScale != null) {
        return explicitScale;
      }
    }

    if (resolvedRanges.length == 1) {
      if (effectiveDataType.isContinue && resolvedRanges.colors != null) {
        final continuous = _tryInferContinuousScale(
          dataType: effectiveDataType,
          source: source,
          stats: stats,
          ranges: resolvedRanges,
          spec: spec,
        );
        if (continuous != null) {
          return continuous;
        }
      }
      return _buildConstantScale(_materializeDomains(source, spec), resolvedRanges);
    }

    if (effectiveDataType.isContinue) {
      final scale = _tryInferContinuousScale(
        dataType: effectiveDataType,
        source: source,
        stats: stats,
        ranges: resolvedRanges,
        spec: spec,
        scaleType: explicitType == ScaleType.log ? ScaleType.linear : null,
      );
      if (scale != null) {
        return scale;
      }
    }

    return _buildOrdinalScale(_materializeDomains(source, spec), resolvedRanges, spec);
  }

  ///构建显式颜色 Scale，显式 color 类型固定按线性语义解析
  Scale? buildExplicitColorScale({
    required DataType dataType,
    required List<Object> domains,
    required List<Object?> ranges,
    required ScaleSpec spec,
  }) {
    final resolvedRanges = _normalizeRanges(ranges);
    if (resolvedRanges == null) {
      return null;
    }
    final stats = InferUtil.inspectDomains(domains);
    if (stats.isEmpty) {
      return null;
    }
    return _inferContinuousScale(
      dataType: dataType,
      source: domains,
      stats: stats,
      ranges: resolvedRanges,
      spec: spec,
      scaleType: ScaleType.linear,
    );
  }

  Scale? _tryBuildExplicitScale({
    required ScaleType type,
    required DataType dataType,
    required Iterable<Object> source,
    required DomainStats stats,
    required _NormalizedColorRanges ranges,
    required ScaleSpec spec,
  }) {
    try {
      return _buildExplicitScale(
        type: type,
        dataType: dataType,
        source: source,
        stats: stats,
        ranges: ranges,
        spec: spec,
      );
    } catch (e, s) {
      logW(e, s);
      return null;
    }
  }

  Scale? _buildExplicitScale({
    required ScaleType type,
    required DataType dataType,
    required Iterable<Object> source,
    required DomainStats stats,
    required _NormalizedColorRanges ranges,
    required ScaleSpec spec,
  }) {
    switch (type) {
      case ScaleType.ordinal:
      case ScaleType.band:
      case ScaleType.point:
        return _buildOrdinalScale(_materializeDomains(source, spec), ranges, spec);

      case ScaleType.constant:
        return _buildConstantScale(_materializeDomains(source, spec), ranges);

      case ScaleType.identity:
        final resolvedDomains = _materializeDomains(source, spec);
        return Identity<Object, Object>(domain: resolvedDomains, range: resolvedDomains);

      case ScaleType.quantile:
        final numericDomains = InferUtil.tryExtractStrictNumericValues(source);
        if (numericDomains == null) {
          return null;
        }
        return _buildQuantileScale(numericDomains, ranges, spec);

      case ScaleType.quantize:
        if (!dataType.isNumber) {
          return null;
        }
        final domainRange = InferUtil.tryContinuousRangeFromStats(stats, DataType.number, start0: false);
        if (domainRange == null) {
          return null;
        }
        return _buildQuantizeScale(domainRange, ranges, spec);

      case ScaleType.threshold:
        final numericDomains = InferUtil.tryExtractStrictNumericValues(source);
        if (numericDomains == null || ranges.length != numericDomains.length + 1) {
          return null;
        }
        numericDomains.sort();
        return _buildThresholdScale(numericDomains, ranges, spec);

      case ScaleType.color:
        return _inferContinuousScale(
          dataType: dataType,
          source: source,
          stats: stats,
          ranges: ranges,
          spec: spec,
          scaleType: ScaleType.linear,
        );

      case ScaleType.linear:
      case ScaleType.log:
      case ScaleType.power:
      case ScaleType.diverging:
      case ScaleType.interpolated:
      case ScaleType.sequential:
      case ScaleType.time:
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
    }
  }

  Scale? _tryInferContinuousScale({
    required DataType dataType,
    required Iterable<Object> source,
    required DomainStats stats,
    required _NormalizedColorRanges ranges,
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

  ///推断连续颜色或样式 Scale，只接受严格数值或时间值域
  Scale? _inferContinuousScale({
    required DataType dataType,
    required Iterable<Object> source,
    required DomainStats stats,
    required _NormalizedColorRanges ranges,
    required ScaleSpec spec,
    ScaleType? scaleType,
  }) {
    if (ranges.length == 0) {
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

    final colors = ranges.colors;
    if (colors != null) {
      return _buildColorScale(
        range: domainRange,
        ranges: colors,
        source: source,
        spec: spec,
        scaleType: resolvedScaleType,
        exponent: exponent,
        reverse: reverse,
      );
    }
    final styles = ranges.styles!;
    if (styles.length < 2) {
      return null;
    }
    return _buildStyleScale(
      range: domainRange,
      ranges: styles,
      source: source,
      spec: spec,
      scaleType: resolvedScaleType,
      exponent: exponent,
      reverse: reverse,
    );
  }

  ColorScale _buildColorScale({
    required Range<double> range,
    required List<Color> ranges,
    required Iterable<Object> source,
    required ScaleSpec spec,
    required ScaleType scaleType,
    required double exponent,
    required bool reverse,
  }) {
    final explicitInterpolator = spec.colorInterpolator;
    final baseInterpolator = ranges.length == 1
        ? const RgbInterpolator()
        : (explicitInterpolator ?? const RgbInterpolator());
    final isPalette = baseInterpolator is PaletteInterpolator;
    final reverseRanges = reverse && !isPalette;
    final effectiveRanges = reverseRanges ? ranges.reversed.toList(growable: false) : ranges;

    final effectiveStops = _resolveContinuousStops(
      explicitStops: spec.stops,
      rangeLength: effectiveRanges.length,
      domainRange: range,
      source: source,
      spec: spec,
      reverse: reverseRanges,
    );

    ColorInterpolator interpolator = effectiveStops == null || effectiveRanges.length == 1
        ? baseInterpolator
        : _StoppedColorInterpolator(
            baseInterpolator,
            effectiveStops,
            effectiveRanges,
          );

    final paletteOffset = spec.paletteOffset;
    if (paletteOffset != null && (effectiveRanges.length > 1 || explicitInterpolator != null)) {
      interpolator = _PaletteOffsetColorInterpolator(interpolator, paletteOffset);
    }
    if (reverse && isPalette) {
      interpolator = _ReverseColorInterpolator(interpolator);
    }

    return ColorScale(
      domainMin: range.start,
      domainMax: range.end,
      ranges: effectiveRanges,
      interpolator: interpolator,
      valueScaleType: scaleType,
      exponent: exponent,
    );
  }

  Scale _buildStyleScale({
    required Range<double> range,
    required List<PaintStyle> ranges,
    required Iterable<Object> source,
    required ScaleSpec spec,
    required ScaleType scaleType,
    required double exponent,
    required bool reverse,
  }) {
    final effectiveRanges = reverse ? ranges.reversed.toList(growable: false) : ranges;
    final lerp = _styleLerp(spec, isPiecewise: effectiveRanges.length > 2);

    if (effectiveRanges.length == 2) {
      return InterpolatedScale<PaintStyle>(
        domainMin: range.start,
        domainMax: range.end,
        rangeMin: effectiveRanges.first,
        rangeMax: effectiveRanges.last,
        lerp: lerp,
        scaleType: scaleType,
        exponent: exponent,
      );
    }

    final stops =
        _resolveContinuousStops(
          explicitStops: spec.stops,
          rangeLength: effectiveRanges.length,
          domainRange: range,
          source: source,
          spec: spec,
          reverse: reverse,
        ) ??
        InferUtil.adjustStops(null, effectiveRanges.length);

    return PiecewiseScale<PaintStyle>(
      domainMin: range.start,
      domainMax: range.end,
      ranges: effectiveRanges,
      stops: stops,
      lerp: lerp,
      scaleType: scaleType,
      exponent: exponent,
    );
  }

  List<double>? _resolveContinuousStops({
    required List<double>? explicitStops,
    required int rangeLength,
    required Range<double> domainRange,
    required Iterable<Object> source,
    required ScaleSpec spec,
    required bool reverse,
  }) {
    if (rangeLength < 2) {
      return null;
    }
    if (explicitStops != null && explicitStops.isNotEmpty) {
      final adjusted = InferUtil.adjustStops(explicitStops, rangeLength);
      if (!reverse) {
        return adjusted;
      }
      return List<double>.generate(adjusted.length, (i) => 1.0 - adjusted[adjusted.length - 1 - i], growable: false);
    }
    if (spec.type == ScaleType.diverging && rangeLength == 3 && spec.domains.length == 3) {
      final pivot = _tryExtractDivergingPivot(source, domainRange);
      if (pivot != null) {
        final t = ((pivot - domainRange.start) / (domainRange.end - domainRange.start)).clamp(0.0, 1.0);
        return reverse ? [0.0, 1.0 - t, 1.0] : [0.0, t, 1.0];
      }
    }
    return null;
  }

  double? _tryExtractDivergingPivot(Iterable<Object> source, Range<double> domainRange) {
    final values = InferUtil.tryExtractStrictNumericValues(source);
    if (values == null || values.length != 3) {
      return null;
    }
    final mid = values[1];
    if (mid > domainRange.start && mid < domainRange.end) {
      return mid;
    }
    return null;
  }

  Scale _buildQuantileScale(List<double> numericDomains, _NormalizedColorRanges ranges, ScaleSpec spec) {
    final reverse = InferUtil.shouldReverseSortedDomain(spec);
    final colors = ranges.colors;
    if (colors != null) {
      final resolved = reverse ? colors.reversed.toList(growable: false) : colors;
      return QuantileScale<Color>(domain: numericDomains, range: resolved);
    }
    final styles = ranges.styles!;
    final resolved = reverse ? styles.reversed.toList(growable: false) : styles;
    return QuantileScale<PaintStyle>(domain: numericDomains, range: resolved);
  }

  Scale _buildQuantizeScale(Range<double> domainRange, _NormalizedColorRanges ranges, ScaleSpec spec) {
    final reverse = InferUtil.shouldReverseSortedDomain(spec);
    final tickCount = spec.splitCount <= 0 ? 5 : spec.splitCount;
    final colors = ranges.colors;
    if (colors != null) {
      final resolved = reverse ? colors.reversed.toList(growable: false) : colors;
      return QuantizeScale<Color>(
        domain: [domainRange.start, domainRange.end],
        range: resolved,
        nice: spec.nice,
        tickCount: tickCount,
      );
    }
    final styles = ranges.styles!;
    final resolved = reverse ? styles.reversed.toList(growable: false) : styles;
    return QuantizeScale<PaintStyle>(
      domain: [domainRange.start, domainRange.end],
      range: resolved,
      nice: spec.nice,
      tickCount: tickCount,
    );
  }

  Scale _buildThresholdScale(List<double> sortedThresholds, _NormalizedColorRanges ranges, ScaleSpec spec) {
    final reverse = InferUtil.shouldReverseSortedDomain(spec);
    final colors = ranges.colors;
    if (colors != null) {
      final resolved = reverse ? colors.reversed.toList(growable: false) : colors;
      return ThresholdScale<Color>(domain: sortedThresholds, range: resolved);
    }
    final styles = ranges.styles!;
    final resolved = reverse ? styles.reversed.toList(growable: false) : styles;
    return ThresholdScale<PaintStyle>(domain: sortedThresholds, range: resolved);
  }

  Scale _buildConstantScale(List<Object> domains, _NormalizedColorRanges ranges) {
    final colors = ranges.colors;
    if (colors != null) {
      final first = colors.first;
      return OrdinalScale<Object, Color>(domain: domains, range: [first], unknown: first);
    }
    final first = ranges.styles!.first;
    return OrdinalScale<Object, PaintStyle>(domain: domains, range: [first], unknown: first);
  }

  Scale _buildOrdinalScale(List<Object> domains, _NormalizedColorRanges ranges, ScaleSpec spec) {
    final colors = ranges.colors;
    if (colors != null) {
      final colorInterpolator = spec.colorInterpolator;
      final resolvedRanges = colorInterpolator == null
          ? InferUtil.fitDiscreteRanges(domains.length, colors)
          : _samplePalette(
              domains.length,
              colors,
              colorInterpolator,
              spec.paletteOffset,
            );
      return OrdinalScale<Object, Color>(
        domain: domains,
        range: resolvedRanges,
      );
    }
    return OrdinalScale<Object, PaintStyle>(
      domain: domains,
      range: InferUtil.fitDiscreteRanges(domains.length, ranges.styles!),
    );
  }

  List<Color> _samplePalette(
    int count,
    List<Color> ranges,
    ColorInterpolator interpolator,
    double Function(double)? offset,
  ) {
    return List<Color>.generate(count, (index) {
      final t = index / count;
      return interpolator.lerp(ranges, offset?.call(t) ?? t);
    }, growable: false);
  }

  _NormalizedColorRanges? _normalizeResolvedRanges(List<Object?> ranges) {
    if (ranges.isEmpty) {
      return null;
    }
    if (ranges is List<Color>) {
      return _NormalizedColorRanges.colors(ranges);
    }
    if (ranges is List<PaintStyle>) {
      return _NormalizedColorRanges.styles(ranges);
    }
    return _normalizeRanges(ranges);
  }

  _NormalizedColorRanges? _normalizeRanges(List<Object?> ranges) {
    if (ranges.isEmpty) {
      return null;
    }
    final first = ranges.first;
    if (first is PaintStyle) {
      final styles = <PaintStyle>[];
      for (final value in ranges) {
        if (value is! PaintStyle) {
          return null;
        }
        styles.add(value);
      }
      return _NormalizedColorRanges.styles(styles);
    }

    final colors = <Color>[];
    for (final value in ranges) {
      if (value is Color) {
        colors.add(value);
      } else if (value is String) {
        final color = ColorUtil.fromStr(value);
        if (color == null) {
          return null;
        }
        colors.add(color);
      } else {
        return null;
      }
    }
    return _NormalizedColorRanges.colors(colors);
  }

  _NormalizedColorRanges? _resolveRanges(List<Object?> ranges, ScaleSpec spec) {
    return _normalizeRanges(spec.ranges.isEmpty ? ranges : spec.ranges);
  }

  List<Object> _materializeDomains(Iterable<Object> source, ScaleSpec spec) {
    final resolved = InferUtil.resolveDomains(source, spec, sort: true);
    return resolved.isEmpty ? const [0] : resolved;
  }

  ValueLerp<PaintStyle> _styleLerp(ScaleSpec spec, {required bool isPiecewise}) {
    final explicitInterpolator = spec.colorInterpolator;
    final paletteOffset = isPiecewise ? null : spec.paletteOffset;
    if (explicitInterpolator == null && paletteOffset == null) {
      return PaintStyle.lerp;
    }

    final interpolator = explicitInterpolator ?? const RgbInterpolator();
    final isRgb = interpolator is RgbInterpolator;
    return (a, b, t) {
      final colorT = paletteOffset?.call(t) ?? t;
      final fillColor = _lerpColorValue(a.fillColor, b.fillColor, colorT, interpolator, isRgb);
      final strokeColor = _lerpColorValue(a.strokeColor, b.strokeColor, colorT, interpolator, isRgb);
      return PaintStyle(
        strokeColor: strokeColor,
        strokeGradient: Gradient.lerp(a.strokeGradient, b.strokeGradient, t),
        strokeWidth: lerpDouble(a.strokeWidth, b.strokeWidth, t)!,
        strokeCap: b.strokeCap,
        strokeJoin: b.strokeJoin,
        fillColor: fillColor,
        fillGradient: Gradient.lerp(a.fillGradient, b.fillGradient, t),
        shadow: BoxShadow.lerpList(a.shadow, b.shadow, t) ?? const [],
      );
    };
  }

  Color? _lerpColorValue(Color? a, Color? b, double t, ColorInterpolator interpolator, bool isRgb) {
    if (a == null || b == null) {
      return Color.lerp(a, b, t);
    }
    if (isRgb) {
      return Color.lerp(a, b, t);
    }
    return interpolator.lerp([a, b], t);
  }

  Scale _defaultScale(Context context, List<Object> domains) {
    final palette = context.option.theme.palette;
    final source = palette.isNotEmpty ? palette : Palette.schemeGnBu[9]!;
    final ranges = InferUtil.fitDiscreteRanges(domains.length, source);
    return OrdinalScale<Object, Color>(domain: domains, range: ranges, unknown: ranges.first);
  }
}

final class _NormalizedColorRanges {
  final List<Color>? colors;
  final List<PaintStyle>? styles;

  const _NormalizedColorRanges.colors(List<Color> this.colors) : styles = null;

  const _NormalizedColorRanges.styles(List<PaintStyle> this.styles) : colors = null;

  int get length => colors?.length ?? styles!.length;
}

/// 反转归一化采样位置（用于 PaletteInterpolator 在逆序 domain 下的颜色映射）
final class _ReverseColorInterpolator implements ColorInterpolator {
  final ColorInterpolator delegate;

  const _ReverseColorInterpolator(this.delegate);

  @override
  Color lerp(List<Color> colors, double t) => delegate.lerp(colors, 1.0 - t.clamp(0.0, 1.0));

  @override
  double invert(List<Color> colors, Color curColor) {
    throw UnsupportedError('ColorScale does not support invert');
  }
}

///在颜色插值前转换归一化采样位置
final class _PaletteOffsetColorInterpolator implements ColorInterpolator {
  final ColorInterpolator delegate;
  final double Function(double) offset;

  const _PaletteOffsetColorInterpolator(this.delegate, this.offset);

  @override
  Color lerp(List<Color> colors, double t) => delegate.lerp(colors, offset(t));

  @override
  double invert(List<Color> colors, Color curColor) {
    throw UnsupportedError('ColorScale does not support invert');
  }
}

///为 ColorScale 添加自定义停靠点支持，同时避免热路径重复分配临时颜色列表
final class _StoppedColorInterpolator implements ColorInterpolator {
  final ColorInterpolator delegate;
  final List<double> stops;
  final bool _isPalette;
  final bool _isRgb;
  final List<List<Color>>? _segments;

  _StoppedColorInterpolator(this.delegate, this.stops, List<Color> ranges)
    : _isPalette = delegate is PaletteInterpolator,
      _isRgb = delegate is RgbInterpolator,
      _segments = (delegate is PaletteInterpolator || delegate is RgbInterpolator)
          ? null
          : List<List<Color>>.generate(
              ranges.length - 1,
              (i) => List<Color>.unmodifiable([ranges[i], ranges[i + 1]]),
              growable: false,
            );

  @override
  Color lerp(List<Color> colors, double t) {
    if (t <= stops.first) {
      return _isPalette ? delegate.lerp(colors, 0.0) : colors.first;
    }
    if (t >= stops.last) {
      return _isPalette ? delegate.lerp(colors, 1.0) : colors.last;
    }

    final index = _segmentIndex(t, stops);
    final start = stops[index];
    final end = stops[index + 1];
    final localT = end <= start ? 0.0 : ((t - start) / (end - start)).clamp(0.0, 1.0).toDouble();

    if (_isPalette) {
      final globalT = (index + localT) / (stops.length - 1);
      return delegate.lerp(colors, globalT);
    }
    if (_isRgb) {
      return Color.lerp(colors[index], colors[index + 1], localT)!;
    }
    final segments = _segments;
    if (segments != null &&
        index < segments.length &&
        colors[index] == segments[index][0] &&
        colors[index + 1] == segments[index][1]) {
      return delegate.lerp(segments[index], localT);
    }
    return delegate.lerp([colors[index], colors[index + 1]], localT);
  }

  @override
  double invert(List<Color> colors, Color curColor) {
    throw UnsupportedError('ColorScale does not support invert');
  }

  int _segmentIndex(double t, List<double> stops) {
    final last = stops.length - 2;
    if (t <= stops.first) {
      return 0;
    }
    if (t >= stops.last) {
      return last;
    }
    var low = 0;
    var high = stops.length - 1;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (stops[middle] <= t) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return (low - 1).clamp(0, last);
  }
}
