import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart' hide Align;

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final areaBandExample = ExampleItem(
  '温差带状图',
  'assets/previews/charts/area/area_band.png',
  sourceCode: exampleSources['charts/area/area_band.dart']!,
  option: _buildBandArea(),
);

const _minDifference = 1.9;
const _maxDifference = 23.6;

Color _bandColor(num difference) => Palette.interpolateReds(
  ((difference - _minDifference) / (_maxDifference - _minDifference)).clamp(0.0, 1.0),
);

ChartOption _buildBandArea() {
  final dp = AssetDataProvider(
    asset: 'assets/data/antv/temperatures3.json',
    transform: [CustomTransform(_encodeBandGradient)],
  );
  return ChartOption(
    padding: const EdgeInsets.all(20),
    legend: Legend(
      type: LegendType.continuous,
      continuous: ContinuousLegendSpec(
        range: LegendRange(
          min: _minDifference,
          max: _maxDifference,
          gradient: LinearGradient(
            colors: [for (var i = 0; i <= 10; i++) Palette.interpolateReds(i / 10)],
          ),
        ),
      ),
    ),
    coord: [
      Cartesian(
        axisStyles: [
          AxisSpec.ofX(
            title: AxisTitle('date', labelStyle: areaAxisTitleStyle),
            label: areaAxisLabel.copyWith(
              rotate: const Angle.degrees(90),
              formatter: areaCalendarLabel,
            ),
            splitLine: SplitLine(dash: [3, 3]),
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY('low, high', labelStyle: areaAxisTitleStyle),
            splitLine: SplitLine(dash: [3, 3]),
          ),
        ],
      ),
    ],
    marks: [
      AreaMark<Map<String, Object?>>(
        encoders: [
          xField(
            'date',
            scale: const ScaleSpec(start0: false, nice: false, tickMethod: AreaCalendarTicks(3)),
          ),
          yFields([
            'low',
            'high',
          ], scale: const ScaleSpec(start0: false, nice: false, interval: 10)),
          styleField('gradient'),
        ],
        dataProvider: dp,
        shaderRectMode: ShaderRectMode.shapeWidth,
      ),
    ],
  );
}

List<Map<String, Object?>> _encodeBandGradient(List<Map<String, Object?>> input) {
  if (input.length < 2) return input;
  final rows = [
    for (final row in input)
      {...row, 'date': areaDatePosition(DateTime.parse(row['date'] as String))},
  ]..sort((a, b) => (a['date'] as double).compareTo(b['date'] as double));
  final dates = [for (final row in rows) row['date'] as double];
  final span = dates.last - dates.first;
  final gradient = PaintStyle.fill(
    fillGradient: LinearGradient(
      colors: [for (final row in rows) _bandColor((row['high'] as num) - (row['low'] as num))],
      stops: [for (final date in dates) span == 0 ? 0 : (date - dates.first) / span],
    ),
  );
  return [
    for (final row in rows) {...row, 'gradient': gradient},
  ];
}
