import 'package:flutter/painting.dart';

import '../../../data/radars_data.dart';
import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final squareRadarExample = ExampleItem(
  "方形雷达图",
  'assets/previews/charts/radar/square_radar.jpg',
  sourceCode: exampleSources['charts/radar/square_radar.dart']!,
  option: _build(),
);

ChartOption _build() {
  return ChartOption(
    marks: [
      LineMark<Map<String, Object>>(
        encoders: [
          Encoder.of(
            dim: Dim.x,
            accessor: (e, _) => e['item'],
            scale: radarCategories(['Design', 'Development', 'Marketing', 'Users']),
          ),
          Encoder.of(
            dim: Dim.y,
            accessor: (e, _) => e['score'],
            scale: const ScaleSpec(domains: [0, 80], splitCount: 4, nice: false),
          ),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(
              strokeColor: Color(0xFF2085EC),
              strokeWidth: 6,
              strokeJoin: StrokeJoin.round,
            ),
          ),
        ],
        dataProvider: ConstDataProvider(RadarsData.squareRadarScores),
      ),
    ],
    coord: [
      Polar(
        centerX: const Num.percent(0.488),
        startAngle: const Angle.degrees(-135),
        outerRadius: const Num.percent(1.075),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        splitUseLine: true,
        axisStyles: const [
          AxisSpec.ofX(
            splitLine: radarGridLines,
            tick: null,
            label: AxisLabel(inside: false, padding: 5, style: radarAxisText),
          ),
          AxisSpec.ofY(
            tick: null,
            label: AxisLabel(inside: true, padding: 0, style: radarAxisText),
            splitLine: radarGridLines,
            splitArea: SplitArea(s1: radarShadedBand, s2: PaintStyle.empty),
          ),
        ],
      ),
    ],
  );
}
