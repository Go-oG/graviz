import 'dart:ui';

import 'package:d_util/d_util.dart' show NormalizedRange;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz_scale/graviz_scale.dart';

void main() {
  const colors = [Color(0xff203040), Color(0xff308020), Color(0xff7834ff)];

  test('closed basis wraps both the segment and fraction at rounded remainders', () {
    const ramp = RgbBasicClosedInterpolator();
    for (final t in [-1e-17, -double.minPositive, -1.0, 1.0]) {
      expect(ramp.lerp(colors, t), ramp.lerp(colors, 0));
    }
    expect(ramp.lerp(colors, -0.25), ramp.lerp(colors, 0.75));
    expect(const RgbBasicInterpolator().lerp(colors, 1), colors.last);
  });

  test('cyclic palettes use the origin for non-finite input', () {
    for (final palette in [Palette.interpolateRainbow, Palette.interpolateSinebow]) {
      for (final t in [double.nan, double.negativeInfinity, double.infinity]) {
        expect(palette(t), palette(0));
      }
      expect(palette(-0.25), palette(0.75));
    }
  });

  test('gamma must be positive and finite', () {
    for (final gamma in [0.0, -1.0, double.nan, double.infinity]) {
      expect(() => GammaInterpolator(gamma), throwsA(isA<AssertionError>()));
    }
  });

  test('tick rounding removes tails at different magnitudes without changing integers', () {
    for (final (value, rounded) in [
      (90.30000000000001, 90.3),
      (100.30000000000001, 100.3),
      (-1200.6000000000001, -1200.6),
      (0.00030000000000000003, 0.0003),
    ]) {
      expect(ScaleUtils.prettyNumber(value), rounded);
      expect(LinearScale().fixFloatingError(value), rounded);
    }
    expect(ScaleUtils.prettyNumber(1234567890123456), 1234567890123456);
    expect(ScaleUtils.prettyNumber(double.maxFinite), double.maxFinite);
    expect(ScaleUtils.prettyNumber(double.minPositive), double.minPositive);
    expect(ScaleUtils.prettyNumber(-0.0).isNegative, isFalse);
    expect(LinearScale().fixFloatingError(-0.0).isNegative, isFalse);
  });

  test('round12 preserves large and non-finite values', () {
    expect(ScaleUtils.round12(0.1234567890128), 0.123456789013);
    for (final n in [1e20, -1e20, double.maxFinite, double.infinity, double.negativeInfinity]) {
      expect(ScaleUtils.round12(n), n);
    }
    expect(ScaleUtils.round12(double.nan).isNaN, isTrue);
  });

  for (final method in [TickMethods.wilkinsonExtended, TickMethods.rPretty]) {
    test('${method.runtimeType} retains distinct ticks in narrow ranges at large offsets', () {
      for (final (start, span) in [(1e20, 1e5), (-1e20, 1e5), (1e12, 0.01), (1e20, 16384.0)]) {
        final end = start + span;
        final ticks = method.ticks(start, end, 5);
        expect(ticks.first, lessThanOrEqualTo(start));
        expect(ticks.last, greaterThanOrEqualTo(end));
        expect(ticks.length, greaterThan(1));
        expect(ticks.every((e) => e.isFinite), isTrue);
        for (var i = 1; i < ticks.length; i++) {
          expect(ticks[i], greaterThan(ticks[i - 1]));
        }
        expect(method.ticks(end, start, 5), ticks.reversed);
      }
    });
  }

  test('ordinary zoom from noon to noon keeps day ticks on midnight', () {
    final s = TimeScale(startTime: DateTime.utc(2025), endTime: DateTime.utc(2025, 1, 31), utc: true);
    final axis = s.computeShowData(
      AxisComputeOption(visibleRange: NormalizedRange.of(0.25, 0.75), includeBuffer: false),
    );
    expect(axis.ticks.map((e) => e.value), [for (var d = 9; d <= 23; d++) DateTime.utc(2025, 1, d)]);
  });

  test('diverging nice expands endpoints while retaining the center', () {
    for (final domain in [
      [0.1, 0.5, 0.9],
      [0.9, 0.5, 0.1],
    ]) {
      final s = DivergingScale(domain: domain, nice: true);
      expect(s.domain, domain.first < domain.last ? [0, 0.5, 1] : [1, 0.5, 0]);
      expect(s.map(0.5), 0.5);
    }
  });

  for (final s in <LinearScale>[DivergingScale(), SequentialScale()]) {
    test('${s.runtimeType} rejects breaks before changing the scale', () {
      const breaks = [BreakOptions(start: 0.2, end: 0.4)];
      final oldDomain = s.domain;
      expect(() => s.update(domain: [0, 0.4, 2], breaks: breaks), throwsArgumentError);
      expect(s.domain, oldDomain);
      expect(s.map(0.5), 0.5);
      s.breaks = breaks;
      expect(s.rebuild, throwsArgumentError);
    });
  }

  test('normalized bands, labels and boundary ticks stay within the axis', () {
    for (final mode in BandMode.values) {
      for (final range in [
        [0, 1],
        [1, 0],
      ]) {
        final s = BandScale(domain: [0, 1, 2], flex: [1, 1, 1], axisMode: mode, range: range);
        final axis = s.computeShowData(const AxisComputeOption(visibleRange: NormalizedRange.full));
        for (final p in [
          for (final b in axis.bands) ...[b.start.value, b.end.value],
          for (final tick in axis.ticks) tick.tick.pos.value,
          for (final label in axis.labels) label.scaleData.pos.value,
        ]) {
          expect(p, inInclusiveRange(0.0, 1.0));
        }
      }
    }
    final px = BandScale(domain: [1, 2], range: [0, 400]);
    expect(px.bandAt(1).end.value, 400);
  });

  test('rounding leaves non-finite outputs untouched', () {
    for (final s in <LinearScale>[
      LinearScale(round: true),
      LinearScale(domain: [0, 1, 2], range: [0, 1, 2], round: true),
      SequentialScale(round: true),
      DivergingScale(round: true),
    ]) {
      expect(s.map(double.infinity), double.infinity);
      expect(s.map(double.negativeInfinity), double.negativeInfinity);
    }
    expect(
      LinearScale(
        round: true,
        interpolate: (a, b) =>
            (t) => double.nan,
      ).map(0.5)!.isNaN,
      isTrue,
    );
  });

  test('log scale treats zero and wrong signs as unknown even with clamp', () {
    for (final clamp in [false, true]) {
      final s = LogScale(unknown: -42, round: true, clamp: clamp);
      expect(s.map(0), -42);
      expect(s.map(-5), -42);
      s.update(domain: [-10, -1]);
      expect(s.map(5), -42);
      expect(s.map(0), -42);
    }
  });

  test('quantiles ignore non-finite samples including after updates', () {
    final s = QuantileScale<String>(domain: [double.nan, 4, 2, double.infinity, 3], range: ['a', 'b']);
    expect(s.domain, [2, 3, 4]);
    expect(s.invert('b'), [3, 4]);
    s.update(domain: [double.nan, double.negativeInfinity]);
    expect(s.map(3), isNull);
    expect(s.getTicks(), isEmpty);
    expect(s.invert('a'), [null, null]);
  });

  test('nice and tickCount updates keep quantile samples and restore raw quantize endpoints', () {
    final q = QuantileScale<String>(domain: [0.9, 0.3, 0.1, 0.7], range: ['a', 'b'], tickMethod: TickMethods.d3Ticks);
    final samples = q.domain;
    final split = q.thresholds.single;
    q.update(nice: true, tickCount: 4);
    expect(q.getTicks().first, 0);
    expect(q.getTicks().last, 1);
    expect(q.tickCount, 4);
    expect(q.domain, samples);
    expect(q.thresholds.single, split);
    expect(q.invert('a'), [0.1, split]);
    expect(q.invert('missing'), [null, null]);
    q.update(nice: false, tickCount: 5);
    expect(q.getTicks(), TickMethods.d3Ticks.ticks(0.1, 0.9, 5));

    final z = QuantizeScale<String>(domain: [0.9, 0.1], range: ['a', 'b'], tickMethod: TickMethods.d3Ticks);
    z.update(nice: true, tickCount: 4);
    expect(z.domain, [1, 0]);
    expect(z.tickCount, 4);
    expect(z.invert('a'), [1, 0.5]);
    expect(z.invert('missing'), [null, null]);
    z.update(nice: false);
    expect(z.domain, [0.9, 0.1]);
    z.update(domain: [2.1, 3.9], nice: true, tickCount: 5);
    z.update(nice: false);
    expect(z.domain, [2.1, 3.9]);
  });

  test('palette fast paths agree with the original CubeHelix color formulas', () {
    for (final t in [0.0, 0.29, 0.5, 0.93]) {
      final ts = (t - 0.5).abs();
      expect(Palette.interpolateRainbow(t), CubeHelixColor(360 * t - 100, 1.5 - 1.5 * ts, 0.8 - 0.9 * ts).toColor());
      expect(
        Palette.interpolateWarm(t),
        CubeHelixColor.lerp(
          const CubeHelixColor(-100, 0.75, 0.35),
          const CubeHelixColor(80, 1.5, 0.8),
          t,
          useLong: true,
        ).toColor(),
      );
    }
  });

  test('diverging direction matches its first three stops and log validates interior stops', () {
    final diverging = DivergingScale(domain: [0, 5, 10, -1]);
    expect(diverging.map(0), 0);
    expect(diverging.map(5), 0.5);
    expect(diverging.map(10), 1);
    expect(() => LogScale(domain: [1, 0, 10], range: [0, 0.5, 1]), throwsArgumentError);
    expect(() => LogScale(domain: [1, -2, 10], range: [0, 0.5, 1]), throwsArgumentError);
  });

  test('continuous axis filtering scales tolerance with tiny domains', () {
    final tiny = LinearScale(domain: [1e-12, 5e-12], tickMethod: TickMethods.rPretty);
    final axis = tiny.computeShowData(
      const AxisComputeOption(visibleRange: NormalizedRange.full, includeBuffer: false),
    );
    for (final tick in axis.ticks) {
      final value = tick.value as num;
      expect(value, inInclusiveRange(1e-12 - 1e-20, 5e-12 + 1e-20));
    }
  });
}
