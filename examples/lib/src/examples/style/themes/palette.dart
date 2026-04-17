import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final paletteExample = ExampleItem(
  'Palette',
  'assets/previews/style/themes/palette.png',
  sourceCode: exampleSources['style/themes/palette.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.fromLTRB(10, 10, 8, 8),
    legend: const Legend(show: false),
    theme: ChartTheme.light.copyWith(
      palette: const [
        Color(0xff669afa),
        Color(0xff6ed2d5),
        Color(0xffeba573),
        Color(0xffdba0fa),
        Color(0xff9782f9),
        Color(0xff8acd63),
        Color(0xffc6a755),
        Color(0xfff6a3d4),
        Color(0xff63a5c1),
        Color(0xff6acd90),
        Color(0xffbcc854),
        Color(0xffad79ff),
        Color(0xffff9c00),
        Color(0xff00c2ff),
      ],
    ),
    coord: [
      Cartesian(
        axisStyles: [
          AxisSpec.ofX(
            label: AxisLabel(style: _axisLabel, formatter: _formatDate),
          ),
          AxisSpec.ofY(
            label: AxisLabel(style: _axisLabel, formatter: _compact),
          ),
        ],
      ),
    ],
    marks: [
      AreaMark<Map<String, Object?>>(
        dataProvider: AssetDataProvider(
          asset: 'assets/data/antv/unemployment-by-industry.json',
        ),
        encoders: [
          Encoder.of(
            dim: Dim.x,
            fieldName: 'date',
            accessor: (row, _) {
              final date = DateTime.parse(row['date'] as String);
              return (date.year - 2000) * 12 + date.month - 1;
            },
            scale: const ScaleSpec(nice: false, interval: 18),
          ),
          yField(
            'unemployed',
            scale: const ScaleSpec(domains: [0, 20000], nice: false, interval: 5000),
          ),
          styleField('industry'),
        ],
        transforms: [const StackMarkTransform()],
        lineStyle: const MonotoneXCurve(smooth: 0.25),
      ),
    ],
    interactions: [TooltipInteraction(shared: true)],
  ),
);

const _axisLabel = LabelStyle(
  textStyle: TextStyle(color: Color(0xff303030), fontSize: 9, fontFamily: 'NotoSansSC'),
);

String? _formatDate(Object? value) {
  if (value is! num) return null;
  return DateTime.utc(2000, 1 + value.round()).toIso8601String().replaceFirst('T00:00:00.000Z', '');
}

String? _compact(Object? value) {
  if (value is! num) return null;
  return value == 0 ? '0' : '${value ~/ 1000}K';
}
