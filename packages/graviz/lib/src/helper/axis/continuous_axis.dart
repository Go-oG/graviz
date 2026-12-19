import 'dart:math' as math;

import 'package:graviz/graviz.dart';

typedef _AxisPoint = ({double pos, Object value});

/// 视口只决定取哪些刻度,刻度和图元始终使用同一个全域比例尺定位
abstract final class ContinuousAxis {
  static final _trailingZero = RegExp(r'\.0$');

  static AxisShowData? calculate(
    ContinuousScale<dynamic, num> scale,
    AxisSpec? axis,
    AxisComputeOption options,
  ) {
    final query = options.queryRange(isCategory: false);
    final first = scale.range.first.toDouble();
    final last = scale.range.last.toDouble();
    final lo = math.max(query.begin.value, math.min(first, last));
    final hi = math.min(query.end.value, math.max(first, last));
    if (lo > hi) return _build(scale, axis, options.visibleRange, query, const []);
    if (lo == hi) {
      final value = _invert(scale, lo);
      return _build(scale, axis, options.visibleRange, query, [
        if (value != null) (pos: lo, value: value),
      ]);
    }

    // 缓冲区只扩展查询范围，不降低可见区域内的刻度精度。
    final count = (options.effectiveSplitCount * query.range / options.visibleRange.range).round();
    final start = _invert(scale, lo);
    final end = _invert(scale, hi);
    final Iterable<Object> values;
    if (scale is TimeScale && start is DateTime && end is DateTime) {
      // 原有日历单位已经足够密时保持它，避免刚放大反而从天退回到周。
      final span = end.difference(start).inMilliseconds.abs();
      if (lo == query.begin &&
          hi == query.end &&
          scale.tickMethod is D3TimeTickMethod &&
          scale.timeAllCount <= 2000 &&
          span >= count * durationOfTimeUnit(scale.timeUnit)) {
        return null;
      }
      // TimeScale.getTickOption 固定了初始时间单位，缩放时让时间算法重新选择日历间隔。
      final utc = scale.utc;
      values = scale.tickMethod
          .ticks(
            start.millisecondsSinceEpoch,
            end.millisecondsSinceEpoch,
            count,
            D3TimeTickOptions(utc: utc),
          )
          .map((ms) => DateTime.fromMillisecondsSinceEpoch(ms.round(), isUtc: utc));
    } else if (start is num && end is num && start.isFinite && end.isFinite) {
      final a = scale.fixFloatingError(start.toDouble());
      final b = scale.fixFloatingError(end.toDouble());
      values = _numberTicks(
        scale,
        math.min(a, b),
        math.max(a, b),
        count,
        options,
      ).map((value) => scale.fixFloatingError(value.toDouble()));
    } else {
      return null;
    }

    final epsilon = math.min(Viewport.defaultEpsilon, query.range * 1e-6);
    final points = <_AxisPoint>[];
    for (final value in values) {
      final pos = scale.mapDomainPosition(value);
      if (pos == null || pos < lo - epsilon || pos > hi + epsilon || !pos.isFinite) continue;
      points.add((pos: pos.clamp(0.0, 1.0), value: value));
    }
    points.sort((a, b) => a.pos.compareTo(b.pos));
    final unique = <_AxisPoint>[];
    for (final point in points) {
      if (unique.isEmpty || point.pos - unique.last.pos > epsilon) unique.add(point);
    }
    return _build(scale, axis, options.visibleRange, query, unique);
  }

  static Object? _invert(ContinuousScale<dynamic, num> scale, double position) {
    final value = scale.invert(position);
    if (value != null || (scale is! SequentialScale && scale is! DivergingScale)) return value;
    if (position == scale.range.first) return scale.domain.first;
    if (position == scale.range.last) return scale.domain.last;
    // 位置通道的序列和发散尺度没有 invert，按其单调插值反查可见端点。
    var a = (scale.domain.first as num).toDouble();
    var b = (scale.domain.last as num).toDouble();
    final ascending = scale.range.first < scale.range.last;
    for (var i = 0; i < 54; i++) {
      final mid = (a + b) / 2;
      final mapped = scale.mapDomainPosition(mid);
      if (mapped == null || !mapped.isFinite) return null;
      if (mapped == position) return mid;
      if ((mapped < position) == ascending) {
        a = mid;
      } else {
        b = mid;
      }
    }
    return (a + b) / 2;
  }

  static List<num> _numberTicks(
    ContinuousScale scale,
    double min,
    double max,
    int count,
    AxisComputeOption options,
  ) {
    double? positive(double? v) => v != null && v.isFinite && v > 0 ? v : null;
    if (scale.breaks?.isNotEmpty == true) {
      return TickMethods.d3Ticks.ticks(min, max, count, D3LinearTickOptions(breaks: scale.breaks!));
    }
    final interval = positive(options.interval);
    final lower = positive(options.minInterval);
    final upper = positive(options.maxInterval);
    if (max > min && (interval != null || lower != null || upper != null)) {
      final nice = LinearNice.nice(
        min,
        max,
        start0: false,
        splitCount: count,
        interval: interval,
        minInterval: lower,
        maxInterval: upper,
      );
      // 按下标构造，避免小步长累加误差或异常配置造成无限循环。
      final steps = (nice.maxValue - nice.minValue) / nice.interval;
      if (steps.isFinite && steps <= 10000) {
        return List.generate(steps.round() + 1, (i) => nice.minValue + i * nice.interval);
      }
    }
    return scale.tickMethod.ticks(min, max, count, scale.getTickOption());
  }

  static AxisShowData synchronize(Scale scale, AxisSpec axis, AxisShowData result, List<Normalized> slots) {
    final points = <_AxisPoint>[];
    for (final pos in slots) {
      if (!result.visibleRange.contains(pos)) continue;
      final value = scale is ContinuousScale<dynamic, num> ? _invert(scale, pos.value) : scale.invert(pos.value);
      if (value != null) points.add((pos: pos.value, value: value));
    }
    return _build(scale, axis, result.visibleRange, result.queryRange, points);
  }

  static AxisShowData _build(
    Scale scale,
    AxisSpec? axis,
    NormalizedRange visible,
    NormalizedRange query,
    List<_AxisPoint> points,
  ) {
    final bands = [
      for (var i = 0; i + 1 < points.length; i++)
        ScaleBand(index: i, allBandCount: points.length - 1, start: points[i].pos, end: points[i + 1].pos),
    ];
    final ticks = <AxisTickInfo>[];
    final labels = <AxisLabelInfo>[];
    final texts = _formatLabels(scale, axis, points);
    for (final (i, point) in points.indexed) {
      final data = ScaleData(
        index: i,
        allIndex: points.length,
        pos: Normalized(point.pos),
        value: point.value,
        band: bands.isEmpty ? null : bands[math.min(i, bands.length - 1)],
      );
      ticks.add(AxisTickInfo(tick: data, value: point.value, label: texts[i]));
      labels.add(AxisLabelInfo(scaleData: data, value: point.value, label: texts[i]));
    }
    return AxisShowData(
      scaleType: scale.scaleType,
      visibleRange: visible,
      queryRange: query,
      ticks: ticks,
      labels: labels,
      bands: bands,
      splitLines: ticks,
      splitAreas: bands,
    );
  }

  static List<String> _formatLabels(Scale scale, AxisSpec? axis, List<_AxisPoint> points) {
    final unit = scale is TimeScale ? _timeUnit(points, scale.timeUnit) : TimeUnit.day;
    final texts = [for (final p in points) AxisHelper.formatLabel(axis, p.value, unit: unit)];
    if (axis?.label?.formatter != null || texts.toSet().length == texts.length) return texts;

    // 跨天或跨小时的时间刻度可能同名，补齐日期或时分信息。
    if (scale is TimeScale) {
      final pattern = switch (unit) {
        TimeUnit.millisecond => 'HH:mm:ss.SSS',
        TimeUnit.second => 'HH:mm:ss',
        TimeUnit.hour || TimeUnit.minute => 'MM-dd HH:mm',
        _ => 'yyyy-MM-dd',
      };
      final formatter = TimeFormatter(pattern: pattern);
      return [for (final p in points) formatter.format(p.value as DateTime)];
    }

    // 默认两位小数或紧凑计数法使相邻刻度同名时，显示修正浮点尾差后的原值。
    return [for (final p in points) p.value.toString().replaceFirst(_trailingZero, '')];
  }

  static TimeUnit _timeUnit(List<_AxisPoint> points, TimeUnit fallback) {
    if (points.isEmpty) return fallback;
    var unit = TimeUnit.year;
    for (final point in points) {
      final date = point.value as DateTime;
      final precision = switch (date) {
        DateTime(millisecond: != 0) => TimeUnit.millisecond,
        DateTime(second: != 0) => TimeUnit.second,
        DateTime(minute: != 0) => TimeUnit.minute,
        DateTime(hour: != 0) => TimeUnit.hour,
        DateTime(day: != 1) => TimeUnit.day,
        DateTime(month: != 1) => TimeUnit.month,
        _ => TimeUnit.year,
      };
      if (precision.index > unit.index) unit = precision;
    }
    return unit;
  }
}
