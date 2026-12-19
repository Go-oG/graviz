import 'dart:math' as math;

import 'package:graviz_scale/graviz_scale.dart';

/// 基础线性连续尺度
class LinearScale extends ContinuousScale<num, num> {
  List<num>? _breakSourceDomain;
  List<num>? _breakSourceRange;
  List<BreakOptions>? _breakSourceBreaks;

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
  });

  @override
  void prepareDomainAndRange() {
    final requested = _breakSourceBreaks ?? breaks;
    if (requested == null || requested.isEmpty) {
      super.prepareDomainAndRange();
      return;
    }
    // 以用户给出的端点重算，避免重复 rebuild 时再次压缩同一断轴。
    final source = _breakSourceDomain ??= domain;
    final outputRange = _breakSourceRange ??= range;
    _breakSourceBreaks ??= List.unmodifiable(requested);
    final low = math.min(source.first, source.last);
    final high = math.max(source.first, source.last);
    final active =
        requested
            .where((b) => low < b.start && b.start < b.end && b.end < high)
            .toList()
          ..sort((a, b) => a.start.compareTo(b.start));
    breaks = List.unmodifiable(active);
    if (active.isEmpty) {
      super.prepareDomainAndRange();
      return;
    }
    final endpoints = nice && active.length < 2
        ? niceTickMethod.ticks(low, high, tickCount)
        : [low, high];
    final min = math.min(low, endpoints.first);
    final max = math.max(high, endpoints.last);
    final ticks = TickMethods.d3Ticks.ticks(
      min,
      max,
      tickCount,
      D3LinearTickOptions(breaks: active),
    );
    if (ticks.isEmpty) {
      ticks.addAll([
        for (final b in active) ...[b.start, b.end],
      ]);
    }
    if (ticks.first != min) ticks.insert(0, min);
    if (ticks.last != max) ticks.add(max);

    // 在 [0,1] 上应用间隙和边界限制，最后投影到实际输出范围。
    final positions = [for (final tick in ticks) (tick - min) / (max - min)];
    final edges = <num>{};
    for (final b in active) {
      final i = ticks.indexOf(b.start);
      final j = ticks.indexOf(b.end);
      if (i < 0 || j < 0) continue;
      final center = switch (b.compress) {
        'start' => positions[i],
        'end' => positions[j],
        _ => (positions[i] + positions[j]) / 2,
      };
      final gap = b.gap.clamp(0.0, 0.6);
      final midpoint = center.clamp(0.2 + gap / 2, 0.8 - gap / 2);
      positions[i] = midpoint - gap / 2;
      positions[j] = midpoint + gap / 2;
      edges.addAll([b.start, b.end]);
    }

    // 优先保留断点，跳过被间隙覆盖的普通刻度。
    final stops = <num>[];
    final values = <num>[];
    final descending = source.first > source.last;
    final r0 = descending ? outputRange.last : outputRange.first;
    final r1 = descending ? outputRange.first : outputRange.last;
    for (var i = 0; i < ticks.length; i++) {
      final value = positions[i];
      if (edges.contains(ticks[i])) {
        while (stops.isNotEmpty &&
            !edges.contains(stops.last) &&
            values.last >= value) {
          stops.removeLast();
          values.removeLast();
        }
      }
      if (values.isNotEmpty && value < values.last) continue;
      if (!edges.contains(ticks[i]) &&
          values.isNotEmpty &&
          value == values.last) {
        continue;
      }
      stops.add(ticks[i]);
      values.add(value);
    }
    final mapped = values.map((v) => r0 + (r1 - r0) * v);
    setDomain(descending ? stops.reversed : stops);
    setRange(descending ? mapped.toList().reversed : mapped);
  }

  @override
  List<num> getTicks() =>
      breaks?.isNotEmpty == true ? List.of(domain) : super.getTicks();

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
    final originalDomain = domain ?? _breakSourceDomain;
    final originalRange = range ?? _breakSourceRange;
    final originalBreaks = breaks ?? _breakSourceBreaks;
    _breakSourceDomain = _breakSourceRange = null;
    _breakSourceBreaks = null;
    super.update(
      domain: originalDomain,
      range: originalRange,
      breaks: originalBreaks,
      unknown: unknown,
      nice: nice,
      clamp: clamp,
      round: round,
      interpolate: interpolate,
      tickCount: tickCount,
      tickMethod: tickMethod,
      niceTickMethod: niceTickMethod,
    );
  }

  @override
  List<ScaleTransform> chooseTransforms() => const [
    ContinuousScale.identity,
    ContinuousScale.identity,
  ];

  @override
  ScaleType get scaleType => ScaleType.linear;
}
