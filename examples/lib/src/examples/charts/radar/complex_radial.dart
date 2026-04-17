import 'dart:math' as math;
import 'dart:ui';

import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final complexRadialExample = ExampleItem(
  "复杂雷达图",
  'assets/previews/charts/radar/complex_radial.jpg',
  sourceCode: exampleSources['charts/radar/complex_radial.dart']!,
  option: _build(),
);

ChartOption _build() {
  double radialWaveY(int x) {
    final radians = (x % 60) / 60 * math.pi;
    return math.sin(radians) * 1.5;
  }

  List<Map<String, Object>> data = [
    for (var x = 0; x <= 360; x++) {'x': x, 'y': radialWaveY(x)},
  ];

  final dp = ConstDataProvider(data);

  return ChartOption(
    marks: [
      LineMark<Map<String, Object>>(
        encoders: [
          Encoder.of(
            dim: Dim.x,
            accessor: (e, _) => e['x'],
            scale: const ScaleSpec(domains: [0, 360], splitCount: 18, nice: false),
          ),
          Encoder.of(
            dim: Dim.y,
            accessor: (e, _) => e['y'],
            scale: const ScaleSpec(domains: [0, 1.5], nice: false),
          ),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(strokeColor: Color(0xFFE69A35), strokeWidth: 2),
          ),
        ],
        dataProvider: dp,
      ),
    ],
    coord: [
      Polar(
        centerX: const Num.percent(0.486),
        centerY: const Num.percent(0.504),
        outerRadius: const Num.percent(0.89),
        axisStyles: const [
          AxisSpec.ofX(
            line: AxisLine(style: radarAxisStroke),
            tick: AxisTick(inside: false, tick: MainTick(length: 4, style: radarAxisStroke)),
            label: AxisLabel(inside: false, padding: 5, showMinLabel: false, style: radarAxisText),
          ),
          AxisSpec.ofY(enable: false),
        ],
      ),
    ],
  );
}
