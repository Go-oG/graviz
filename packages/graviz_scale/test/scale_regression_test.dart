import 'dart:ui';

import 'package:d_util/d_util.dart' show Normalized, NormalizedRange;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz_scale/graviz_scale.dart';

void main() {
  test('clamp operates on the transformed domain in both directions', () {
    for (final scale in [
      LogScale(domain: [1, 10], clamp: true),
      PowScale(domain: [1, 10], clamp: true),
      LogScale(domain: [-10, -1], range: [1, 0], clamp: true),
      PowScale(domain: [10, 1], range: [1, 0], clamp: true),
    ]) {
      for (final x in [scale.domain.first, scale.domain.last, (scale.domain.first + scale.domain.last) / 2]) {
        expect(scale.invert(scale.map(x)!), closeTo(x, 1e-9));
      }
      for (final y in [-1, 2]) {
        expect(scale.map(scale.invert(y)!), closeTo(y.clamp(0, 1), 1e-9));
      }
    }
  });

  test('round follows custom interpolation and does not round the inverse', () {
    final s = LinearScale(
      range: [0, 10],
      round: true,
      interpolate: (a, b) =>
          (t) => 10 * t * t,
    );
    expect(s.map(0.6), 4);
    expect(s.invert(4), closeTo(0.4, 1e-10));
    s.update(domain: [0, 1, 2], range: [0, 10, 20]);
    expect(s.map(1.6), 4);
    expect(LinearScale(range: [0, 10], round: true).map(0.46), 5);
  });

  test('nice preserves interior stops and updates keep read-only snapshots', () {
    final s = LinearScale(domain: [1.1, 4, 9.9], range: [1, 0.3, 0], nice: true);
    expect(s.domain[1], 4);
    expect(s.map(4), closeTo(0.3, 1e-9));
    s.update(domain: [10, 6, 0], range: [0, 2, 3], nice: false);
    expect(s.map(8), 1);
    expect(s.invert(2.5), closeTo(3, 1e-9));
    expect(() => s.domain[0] = 2, throwsUnsupportedError);
    expect(() => s.range.add(1), throwsUnsupportedError);
  });

  test('axis splits use visible domain and format each value once', () {
    final s = LinearScale(domain: [0, 1000]);
    final zoom = NormalizedRange.of(0.4, 0.5);
    var calls = 0;
    final axis = s.computeShowData(
      AxisComputeOption(
        visibleRange: zoom,
        includeBuffer: false,
        splitCount: 5,
        formatLabel: (v, u) {
          calls++;
          return '$v';
        },
      ),
    );
    expect(axis.ticks.map((e) => e.value), [400, 420, 440, 460, 480, 500]);
    expect(calls, axis.ticks.length);
    expect(identical(axis.ticks.first.tick, axis.labels.first.scaleData), isTrue);
    for (final opt in [
      AxisComputeOption(visibleRange: zoom, includeBuffer: false, interval: 25),
      AxisComputeOption(visibleRange: zoom, includeBuffer: false, minInterval: 25),
      AxisComputeOption(visibleRange: zoom, includeBuffer: false, maxInterval: 25, splitCount: 2),
    ]) {
      expect(s.computeShowData(opt).ticks.map((e) => e.value), [400, 425, 450, 475, 500]);
    }
  });

  test('axis breaks use relative coordinates for pixel and reversed ranges', () {
    for (final r in <List<num>>[
      [0, 400],
      [400, 0],
      [-400, -100],
    ]) {
      final s = LinearScale(domain: [0, 100], range: r, breaks: const [BreakOptions(start: 20, end: 80, gap: 0.1)]);
      expect(s.map(20), closeTo(r.first + (r.last - r.first) * 0.45, 1e-8));
      expect(s.map(80), closeTo(r.first + (r.last - r.first) * 0.55, 1e-8));
      expect(s.invert(s.map(50)!), closeTo(50, 1e-8));
      s.update(breaks: []);
      expect(s.map(20), closeTo(r.first + (r.last - r.first) * 0.2, 1e-8));
    }
  });

  test('band hits respect sorted categories and boundary positions', () {
    for (final mode in BandMode.values) {
      final s = BandScale<int>(domain: [2, 3, 1], compare: (a, b) => a.compareTo(b), axisMode: mode);
      expect(s.indexOfDomain(1), 0);
      expect(s.invert(0.41), 2);
      expect(s.labelAtPosition(const Normalized(0.9))?.value, 3);
      expect(
        s.computeShowData(const AxisComputeOption(visibleRange: NormalizedRange.full)).labels.map((e) => e.value),
        [1, 2, 3],
      );
    }
  });

  test('ordinal keys retain native equality', () {
    final a = Object(), b = Object();
    final s = OrdinalScale<Object, int>(domain: [1, '1', a, b], range: [1, 2, 3, 4]);
    expect(s.map('1'), 2);
    expect(s.map(b), 4);
  });

  test('date formatting does not re-tokenize English month names', () {
    expect(formatDate(DateTime(2025, 4, 8, 16), 'MMMM MMM MM M A'), 'April Apr 04 4 PM');
    expect(formatDate(DateTime(2025, 8), 'MMMM MMM A'), 'August Aug AM');
  });

  test('UTC intervals interpret local inputs as instants', () {
    final local = DateTime.utc(2025, 4, 1, 23, 50).toLocal();
    expect(Intervals.utcDay.floor(local), DateTime.utc(2025, 4));
    expect(Intervals.utcMonth.ceil(local), DateTime.utc(2025, 5));
    expect(Intervals.utcHour.floor(local, 6), DateTime.utc(2025, 4, 1, 18));
    expect(Intervals.utcMillisecond.floor(local).isUtc, isTrue);
  });

  test('ramps clamp invalid positions and observe list changes', () {
    for (final fn in [
      Palette.interpolateViridis,
      Palette.interpolateMagma,
      Palette.interpolatePlasma,
      Palette.interpolateInferno,
    ]) {
      expect(fn(-1), fn(0));
      expect(fn(2), fn(1));
      expect(fn(double.nan), isA<Color>());
    }
    final colors = [const Color(0xff000000), const Color(0xff00ff00)];
    const basis = RgbBasicInterpolator();
    final initial = basis.lerp(colors, 0);
    colors[0] = const Color(0xffff0000);
    expect(basis.lerp(colors, 0), isNot(initial));
  });

  test('quantize and quantile handle empty and unordered inputs', () {
    expect(QuantizeScale<String>().map(0.1), isNull);
    expect(QuantizeScale<int>(range: []).map(1), isNull);
    final s = QuantizeScale<String>(domain: [10, 0], range: ['a', 'b']);
    expect(s.map(8), 'a');
    expect(s.map(2), 'b');
    expect(s.invert('b'), [5, 0]);
    final q = QuantileScale<String>(domain: [4, 1, 5, 2, 3], range: ['a', 'b']);
    expect(q.invert('a'), [1, 3]);
    expect(q.invert('b'), [3, 5]);
  });

  test('tick methods handle descending domains and no candidates', () {
    for (final method in [TickMethods.rPretty, TickMethods.wilkinsonExtended]) {
      expect(method.ticks(10, -2), method.ticks(-2, 10).reversed);
    }
    expect(TickMethods.wilkinsonExtended.ticks(1, 2, 5, const WilkinsonTickOptions(qValues: [])), [1, 2]);
  });

  test('zero exponent is rejected', () {
    expect(() => PowScale(exponent: 0), throwsArgumentError);
  });
}
