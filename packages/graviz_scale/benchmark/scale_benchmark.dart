import 'dart:ui';

import 'package:d_util/d_util.dart' show NormalizedRange;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz_scale/graviz_scale.dart';

// flutter test --no-pub -r expanded benchmark/scale_benchmark.dart
void main() {
  test('scale hot paths', () {
    final linear = LinearScale(domain: [0, 100], clamp: true);
    final poly = LinearScale(domain: [0, 20, 80, 100], range: [0, 0.4, 0.6, 1], clamp: true);
    final lab = ColorScale(
      domainMin: 1,
      domainMax: 101,
      valueScaleType: ScaleType.log,
      ranges: const [Color(0xff200010), Color(0xffaabbee), Color(0xff45bbca)],
      interpolator: const LabInterpolator(),
    );
    final bands = BandScale(
      domain: List.generate(20000, (i) => i),
      range: const [1, 0],
      flex: List.generate(20000, (i) => i % 3 + 1),
      axisMode: BandMode.cb,
    );
    final options = AxisComputeOption(visibleRange: NormalizedRange.of(0.4, 0.402));
    void measure(String name, int count, num Function(int) run) {
      final samples = <int>[];
      num sum = 0;
      for (var round = 0; round < 7; round++) {
        final timer = Stopwatch()..start();
        for (var i = 0; i < count; i++) {
          sum += run(i);
        }
        timer.stop();
        if (round >= 2) samples.add(timer.elapsedMicroseconds);
      }
      samples.sort();
      // ignore: avoid_print
      print('$name x$count median ${samples[2]} us, checksum ${sum.toStringAsFixed(2)}');
      expect(sum.isFinite, isTrue);
    }

    measure('linear.map', 100000, (i) => linear.map(i % 101)!);
    measure('piecewise.map', 100000, (i) => poly.map(i % 101)!);
    measure('log/lab.map', 100000, (i) => lab.map(i % 101 + 1)!.r);
    measure('flex/cb.computeShowData', 20, (i) => bands.computeShowData(options).ticks.length);
    measure('Wilkinson', 1000, (i) => TickMethods.wilkinsonExtended.ticks(1.1, 87.3 + i % 7).length);
  });
}
