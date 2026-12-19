import 'package:d_util/d_util.dart' show Normalized, NormalizedRange, TimeUnit;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz_scale/graviz_scale.dart';

void main() {
  test('power update rebuilds both directions and validates before changing the exponent', () {
    final s = PowScale(domain: [-2, 2], clamp: true);
    expect(s.map(-1), 0.375);
    s.update(exponent: 3, range: [10, 0]);
    expect(s.map(-1), 5.625);
    expect(s.invert(5.625), closeTo(-1, 1e-9));
    expect(() => s.update(exponent: 0), throwsArgumentError);
    expect(s.exponent, 3);
    expect(s.map(-1), 5.625);
    expect(SqrtScale(domain: [-4, 4]).map(-1), 0.25);
  });

  test('single pass rebuilds preserve custom interpolation', () {
    var calls = 0;
    num quadratic(num t) {
      calls++;
      return t * t;
    }

    final seq = SequentialScale(interpolator: quadratic);
    expect(calls, 2);
    expect(seq.map(0.5), 0.25);
    calls = 0;
    seq.update(domain: [3, 1], clamp: true);
    expect(calls, 2);
    expect(seq.map(2), 0.25);
    expect(seq.map(0), 1);
    calls = 0;
    final div = DivergingScale(domain: [10, 2, -1], interpolator: quadratic);
    expect(calls, 3);
    expect(div.map(2), 0.25);
    calls = 0;
    div.update(domain: [-1, 1, 2]);
    expect(calls, 3);
    expect(div.map(0), 0.0625);
    expect(div.map(1.5), 0.5625);
  });

  test('rebuilding compressed domains does not compound gaps or lose endpoints', () {
    final s = LinearScale(
      domain: [101, 1],
      range: [-100, 300],
      breaks: const [BreakOptions(start: 4, end: 8, gap: 0.05)],
    );
    expect(s.map(101), -100);
    expect(s.map(1), 300);
    expect(s.map(4)! - s.map(8)!, closeTo(20, 1e-8));
    final previous = s.range;
    s.rebuild();
    expect(s.range, previous);
    s.update(range: [400, 0]);
    expect(s.map(8)! - s.map(4)!, closeTo(20, 1e-8));
    s.update(breaks: []);
    expect(s.domain, [101, 1]);
    expect(s.range, [400, 0]);
  });

  test('custom factory receives the original range values exactly once per segment', () {
    var calls = 0;
    final s = LinearScale(
      domain: [3, 2, 1],
      range: [10, 20, 30],
      round: true,
      interpolate: (a, b) {
        calls++;
        final x = a as int;
        final y = b as int;
        return (t) => x + (y - x) * t * t;
      },
    );
    expect(calls, 2);
    for (var i = 0; i < 100; i++) {
      expect(s.map(1.5), 28);
    }
    expect(calls, 2);
  });

  test('threshold updates, single bins and empty distributions are safe', () {
    final s = ThresholdScale<String>(domain: [5], range: ['a', 'b']);
    s.update(domain: [10, 20], range: ['l', 'm', 'h']);
    expect(s.map(10), 'm');
    expect(s.invert('m'), [10, 20]);
    s.update(range: [], unknown: 'empty');
    expect(s.map(5), 'empty');
    expect(s.invert('h'), [null, null]);
    final q = QuantileScale<String>(range: ['l', 'h']);
    expect(q.map(1), isNull);
    q.update(domain: [9, 5, 7], range: ['one']);
    expect(q.domain, [5, 7, 9]);
    expect(q.invert('one'), [5, 9]);
    final z = QuantizeScale<num>();
    expect(z.map(0.1), 0.5);
    expect(z.invert(0.5), [0, 1]);
    z.update(domain: [9, 0], range: [1, 2, 3]);
    expect([z.map(9), z.map(6), z.map(3), z.map(0)], [1, 2, 3, 3]);
    for (final type in [ScaleType.threshold, ScaleType.quantize, ScaleType.quantile]) {
      expect(type.isCategory, isFalse);
      expect(type.isContinuous, isTrue);
    }
  });

  test('time updates use original instants and padding is in time steps', () {
    final a = DateTime.utc(2024, 2, 28, 10);
    final b = DateTime.utc(2024, 3, 1, 10);
    final s = TimeScale(startTime: a.toLocal(), endTime: b.toLocal(), utc: true, outPadding: 0.5, clamp: true);
    expect(s.timeAllCount, 3);
    expect(s.map(s.startTime), closeTo(1 / 6, 1e-9));
    expect(s.invert(0), DateTime.utc(2024, 2, 28));
    expect(s.tickAt(1).value, DateTime.utc(2024, 2, 29));
    expect(s.labelAt(1).pos, 0.5);
    s.update(timeUnit: TimeUnit.hour, outPadding: 0, range: [1, 0]);
    expect(s.startTime, a);
    expect(s.timeAllCount, 49);
    expect(s.map(a), 1);
    expect(s.invert(0), b);
    s.update(startTime: b, endTime: a, timeUnit: TimeUnit.day);
    expect(s.labelAtPosition(const Normalized(0.5))?.value, DateTime.utc(2024, 2, 29));
    var calls = 0;
    final result = s.computeShowData(
      AxisComputeOption(
        visibleRange: NormalizedRange.full,
        formatLabel: (v, u) {
          calls++;
          return v.toString();
        },
      ),
    );
    expect(result.ticks.length, 3);
    expect(calls, 3);
  });

  test('zooming inside a day produces ticks inside the requested window', () {
    final scale = TimeScale(startTime: DateTime.utc(2025, 1, 1), endTime: DateTime.utc(2025, 1, 11), utc: true);
    final axis = scale.computeShowData(
      AxisComputeOption(visibleRange: NormalizedRange.of(0.42, 0.46), splitCount: 4, includeBuffer: false),
    );
    expect(axis.ticks.length, greaterThan(1));
    for (final tick in axis.ticks) {
      expect(tick.tick.pos.value, inInclusiveRange(0.42, 0.46));
      expect((tick.value as DateTime).isUtc, isTrue);
    }
  });

  test('calendar intervals and cached time choices handle leap days and reversed domains', () {
    final local = DateTime.utc(2024, 3, 31, 15, 50).toLocal();
    expect(Intervals.utcMonth.floor(local, 3), DateTime.utc(2024));
    expect(Intervals.utcMonth.ceil(local, 3), DateTime.utc(2024, 4));
    expect(Intervals.utcYear.floor(local, 10), DateTime.utc(2020));
    expect(Intervals.utcDay.range(DateTime.utc(2024, 2, 28).toLocal(), DateTime.utc(2024, 3, 2), 1), [
      DateTime.utc(2024, 2, 28),
      DateTime.utc(2024, 2, 29),
      DateTime.utc(2024, 3),
    ]);
    expect(() => Intervals.day.range(local, local, 0), throwsArgumentError);
    expect(d3Time(DateTime.utc(2024), DateTime.utc(2022), 5, durationYear, true), [
      DateTime.utc(2024),
      DateTime.utc(2023),
      DateTime.utc(2022),
    ]);
    expect(d3Time(DateTime.utc(2024), DateTime.utc(2024), 5, durationYear, true), [DateTime.utc(2024)]);
  });

  test('axis honors selected tick method, partial viewport, reverse range and buffer', () {
    final method = _CaptureMethod();
    final s = LinearScale(domain: [0, 100], range: [1, 0], tickMethod: method);
    final data = s.computeShowData(AxisComputeOption(visibleRange: NormalizedRange.of(0.4, 0.6), splitCount: 4));
    expect(method.args, (35, 65, 6));
    expect(data.ticks.map((e) => e.value), [65, 50, 35]);
    expect(data.ticks.first.tick.pos.value, closeTo(0.35, 1e-9));
    expect(ScaleAdapter.mapPosition(s, 'invalid'), isNull);
    for (final tick in [TickMethods.linearNice, TickMethods.logNice, TickMethods.powNice(2)]) {
      expect(tick.ticks(10, 1), tick.ticks(1, 10).reversed);
    }
    final log = LogScale(domain: [1, 1000]);
    final zoom = log.computeShowData(
      AxisComputeOption(visibleRange: NormalizedRange.of(0.33, 0.37), includeBuffer: false),
    );
    expect(zoom.ticks.length, greaterThan(1));
    for (final tick in zoom.ticks) {
      expect(log.map(tick.value as num), closeTo(tick.tick.pos.value, 1e-9));
    }
  });

  test('ordinal reverse lookup retains key types and default object identity', () {
    final a = Object(), b = Object();
    final s = OrdinalScale<int, Object>(domain: [1, 2, 3, 4], range: ['1', 1, a, b]);
    expect(s.invert(1), 2);
    expect(s.invert(a), 3);
    expect(s.invert(b), 4);
    final dates = OrdinalScale<DateTime, int>(domain: [DateTime.utc(2024), DateTime.utc(2024, 2)], range: [0, 1]);
    expect(dates.map(DateTime.utc(2024, 2)), 1);
    final band = BandScale<int>(domain: [2, 1], compare: (a, b) => a.compareTo(b));
    band.map(0);
    expect(band.indexOfDomain(0), 0);
    expect(band.invert(0.1), 0);
    expect(() => band.getDomain()[0] = 5, throwsUnsupportedError);
    expect(() => band.getRange()[0] = 5, throwsUnsupportedError);
  });

  test('normalized lerp caches signed logarithmic and power bounds', () {
    final a = InterpolatedScale<double>(
      domainMin: -100,
      domainMax: -1,
      rangeMin: 0,
      rangeMax: 10,
      scaleType: ScaleType.log,
      lerp: (x, y, t) => x + (y - x) * t,
    );
    expect(a.map(-10), closeTo(5, 1e-9));
    final stops = <double>[0, 0.5, 1];
    final b = PiecewiseScale<double>(
      domainMin: -2,
      domainMax: 2,
      ranges: [0, 10, 40],
      stops: stops,
      scaleType: ScaleType.power,
      lerp: (x, y, t) => x + (y - x) * t,
    );
    stops[1] = 0;
    expect(b.map(-1), 7.5);
    expect(b.map(1), 17.5);
  });
}

class _CaptureMethod implements TickMethod {
  late (num, num, int?) args;
  @override
  List<num> ticks(num start, num stop, [int? count, TickOption? options]) {
    args = (start, stop, count);
    return [start, (start + stop) / 2, stop];
  }
}
