import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final barCorneredRadialExample = ExampleItem(
  "圆角玉珏图",
  'assets/previews/charts/radial/bar_cornered_radial.png',
  sourceCode: exampleSources['charts/radial/bar_cornered_radial.dart']!,
  option: _build(),
);

ChartOption _build() {
  final dp = ConstDataProvider<Map<String, Object>>(
    [
      {"name": "G", "star": 814},
      {"name": "G2", "star": 11425},
      {"name": "G2Plot", "star": 2320},
      {"name": "S2", "star": 968},
      {"name": "F2", "star": 7346},
      {"name": "L7", "star": 2888},
      {"name": "G6", "star": 9314},
      {"name": "X6", "star": 3985},
      {"name": "AVA", "star": 1151},
    ],
    transform: [
      SortTransform((a, b) {
        final v1 = a['star'] as num;
        final v2 = b['star'] as num;
        return v1.compareTo(v2);
      }),
    ],
  );

  return ChartOption(
    marks: [
      IntervalMark<Map<String, Object>>(
        animation: const AnimationSpec(update: AnimData(animation: WaveInAnimation())),
        corner: Corner.all(24),
        clip: false,
        encoders: [
          Encoder.of(
            dim: Dim.y,
            accessor: (e, _) => e['name'],
            scale: const ScaleSpec(innerPadding: 0.6, outerPadding: 0.3),
          ),
          Encoder.of(
            dim: Dim.x,
            accessor: (e, _) => e['star'],
            scale: const ScaleSpec(type: ScaleType.power, base: 0.5, nice: false),
          ),
          Encoder.of(
            dim: Dim.style,
            accessor: (e, _) => e['name'],
            scale: const ScaleSpec(
              ranges: [
                Color(0xFF298AFC),
                Color(0xFF28CBCD),
                Color(0xFFF5915C),
                Color(0xFFD789F9),
                Color(0xFF806BFA),
                Color(0xFF67C633),
                Color(0xFFC59931),
                Color(0xFFFF84D0),
                Color(0xFF3196AE),
              ],
            ),
          ),
        ],
        dataProvider: dp,
        label: DataLabel(
          position: (_) => LabelPosition.centerRight,
          offset: (element) {
            final tangent = _endTangent(element);
            return Offset(math.cos(tangent), math.sin(tangent)) * 5;
          },
          style: (element) {
            final tangent = _endTangent(element);
            return LabelStyle(
              rotate: Angle.radians((tangent + math.pi / 2) % math.pi - math.pi / 2),
              textStyle: const TextStyle(color: Color(0xFF71757D), fontSize: 12, fontFamily: 'NotoSansSC'),
            );
          },
          text: (element) => LabelFormatters.ofDim(element, Dim.x, formatter: (value) => value.toString()),
        ),
      ),
    ],
    coord: [
      Polar(
        centerX: const Num.percent(0.5045),
        centerY: const Num.percent(0.506),
        outerRadius: const Num.percent(0.96),
        sweepAngle: const Angle.degrees(270),
        axisStyles: [
          const AxisSpec.ofX(enable: false),
          AxisSpec.ofY(tick: null, label: radialBandLabels(padding: 3)),
        ],
      ),
    ],
  );
}

double _endTangent(MarkElement element) {
  final boundary = element.boundary;
  return boundary is PolarBoundary ? boundary.endAngle.radians + math.pi / 2 : 0;
}
