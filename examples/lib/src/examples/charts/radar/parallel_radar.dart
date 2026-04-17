import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final parallelRadarExample = ExampleItem(
  '雷达图',
  'assets/previews/charts/radar/parallel_radar.png',
  sourceCode: exampleSources['charts/radar/parallel_radar.dart']!,
  option: _build(),
);

const _metrics = ['economy (mpg)', 'cylinders', 'displacement (cc)', 'power (hp)', 'weight (lb)', '0-60 mph (s)'];
const _line = PaintStyle.stroke(strokeColor: Color(0xFFAAAEAD), strokeWidth: 0.5);

ChartOption _build() {
  final source = AssetDataProvider(
    asset: 'assets/data/antv/cars3.json',
    transform: [FilterTransform((row) => _metrics.every((field) => row[field] is num))],
  );
  return ChartOption(
    marks: [
      LineMark<Map<String, Object?>>(
        encoders: [
          xField('metric', scale: metricRadarCategories(_metrics)),
          Encoder.of(dim: Dim.series, accessor: (_, index) => index),
          Encoder.of(
            dim: Dim.style,
            fieldName: 'weight (lb)',
            accessor: (row, _) => row['weight (lb)'],
            scale: const ScaleSpec(
              type: ScaleType.color,
              colorInterpolator: RgbInterpolator(),
              ranges: [
                Color(0xCC006259),
                Color(0xAA399A91),
                Color(0x55A9DCD4),
                Color(0x55E2C98B),
                Color(0xAABC8D43),
                Color(0xCC86561F),
              ],
            ),
          ),
          Encoder.valueOf(dim: Dim.width, value: 1.15),
        ],
        dataProvider: source,
      ),
    ],
    coord: [
      Radar(
        centerX: const Num.percent(0.484),
        centerY: const Num.percent(0.497),
        outerRadius: const Num.percent(1.115),
        padding: const EdgeInsets.fromLTRB(70, 18, 78, 18),
        angleAxisStyle: const AxisSpec.ofX(
          tick: null,
          label: AxisLabel(
            inside: false,
            layout: AngleLabelLayout.horizontal,
            padding: 3,
            formatter: _metricLabel,
            style: LabelStyle(
              textStyle: TextStyle(color: Color(0xFF505455), fontSize: 10, fontFamily: 'NotoSansSC'),
            ),
          ),
        ),
        axes: [
          for (final field in _metrics)
            RadarAxis.field(
              field,
              scale: const ScaleSpec(start0: false, nice: false),
              axis: AxisSpec.ofY(
                label: null,
                tick: null,
                line: const AxisLine(width: 0.5, style: _line),
                splitLine: field == _metrics.first ? const SplitLine(s1: _line, s2: _line) : null,
              ),
            ),
        ],
      ),
    ],
  );
}

String _metricLabel(Object? value) => value.toString().replaceAll('-', '–');
