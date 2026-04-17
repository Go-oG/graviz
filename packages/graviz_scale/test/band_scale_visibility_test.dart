import 'dart:math' as math;

import 'package:d_util/d_util.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz_scale/graviz_scale.dart';

/// 旧实现的线性扫描，用作二分优化的参照
List<(int, double, double)> _referenceBands(BandScale scale, double start, double end) {
  final minValue = math.min(start, end);
  final maxValue = math.max(start, end);
  final mode = ScaleAdapter.bandModeOf(scale);
  final count = mode == BandMode.bb ? math.max(0, scale.domain.length - 1) : scale.domain.length;
  final result = <(int, double, double)>[];
  var firstVisible = false;
  for (var i = 0; i < count; i++) {
    final band = ScaleAdapter.bandAt(scale, i);
    if (band.end.value >= minValue && band.start.value <= maxValue) {
      result.add((band.index, band.start.value, band.end.value));
      firstVisible = true;
    } else if (firstVisible && band.start.value > maxValue && band.end.value > maxValue) {
      break;
    }
  }
  return result;
}

List<(int, double, double)> _actualBands(BandScale scale, double start, double end) {
  return [
    for (final band in ScaleAdapter.bandsOf(scale, start, end)) (band.index, band.start.value, band.end.value),
  ];
}

void main() {
  const ranges = [
    (0.0, 1.0),
    (0.0, 0.05),
    (0.2, 0.35),
    (0.5, 1.0),
    (0.8, 0.2),
  ];

  for (final mode in BandMode.values) {
    for (final padding in const [0.0, 0.1]) {
      test('bandsOf 与线性扫描一致：$mode padding=$padding 大 domain', () {
        final scale = BandScale<int>(
          domain: List<int>.generate(1000, (i) => i),
          range: const [0, 1],
          axisMode: mode,
          paddingInner: padding,
          paddingOuter: padding,
        );
        for (final (start, end) in ranges) {
          expect(_actualBands(scale, start, end), _referenceBands(scale, start, end));
        }
      });

      test('bandsOf 与线性扫描一致：$mode padding=$padding 小 domain', () {
        final scale = BandScale<int>(
          domain: List<int>.generate(10, (i) => i),
          range: const [0, 1],
          axisMode: mode,
          paddingInner: padding,
          paddingOuter: padding,
        );
        for (final (start, end) in ranges) {
          expect(_actualBands(scale, start, end), _referenceBands(scale, start, end));
        }
      });
    }
  }

  test('bandsOf 对降序 range 保留线性路径结果', () {
    final scale = BandScale<int>(domain: List<int>.generate(200, (i) => i), range: const [1, 0]);
    for (final (start, end) in ranges) {
      expect(_actualBands(scale, start, end), _referenceBands(scale, start, end));
    }
  });

  test('bandsOf 对 flex 配置保留线性路径结果', () {
    final scale = BandScale<int>(
      domain: List<int>.generate(200, (i) => i),
      range: const [0, 1],
      flex: List<num>.generate(200, (i) => 1 + i % 3),
    );
    for (final (start, end) in ranges) {
      expect(_actualBands(scale, start, end), _referenceBands(scale, start, end));
    }
  });

  test('cb 轴边界刻度与可见 band 对齐', () {
    final scale = BandScale<int>(
      domain: List<int>.generate(200, (i) => i),
      range: const [0, 1],
      axisMode: BandMode.cb,
      paddingInner: 0.1,
    );

    final full = scale.computeShowData(const AxisComputeOption(visibleRange: NormalizedRange.full));
    expect(full.labels, hasLength(200));
    expect(full.ticks, hasLength(201));

    final zoomedRange = NormalizedRange.of(0.2, 0.35);
    final zoomed = scale.computeShowData(AxisComputeOption(visibleRange: zoomedRange));
    final visibleBands = ScaleAdapter.bandsOf(scale, zoomedRange.begin, zoomedRange.end);
    expect(zoomed.labels, hasLength(visibleBands.length));

    final starts = {for (final band in visibleBands) band.start.value};
    for (final tick in zoomed.ticks) {
      final start = tick.tick.pos.value;
      final matched = starts.any((value) => (value - start).abs() < 1e-9);
      final isLastBoundary = tick.tick.index == scale.domain.length;
      expect(matched || isLastBoundary, true, reason: 'tick(${tick.tick.index}) at $start should align with a band boundary');
    }
    for (var i = 1; i < zoomed.ticks.length; i++) {
      expect(zoomed.ticks[i].tick.pos.value, greaterThanOrEqualTo(zoomed.ticks[i - 1].tick.pos.value));
    }
  });
}
