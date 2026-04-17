import 'dart:ui';

import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final lineVariableColorExample = ExampleItem(
  '多色折线图',
  'assets/previews/charts/line/line_variable_color.png',
  sourceCode: exampleSources['charts/line/line_variable_color.dart']!,
  option: _buildMultiColorLine(),
);

const _conditions = ['CLR', 'FEW', 'SCT', 'BKN', 'OVC', 'VV'];
const _colors = [
  Color(0xFF29BEFF),
  Color(0xFF72C9F0),
  Color(0xFFA0C6D6),
  Color(0xFF979C9F),
  Color(0xFF666666),
  Color(0xFF4E4E4E),
];
final _firstSunday = DateTime.utc(2019, 11, 10);

ChartOption _buildMultiColorLine() {
  final provider = AssetDataProvider(asset: 'assets/data/antv/temperatures1.json');
  final positions = <Encoder<Map<String, Object?>>>[
    Encoder.of(
      dim: Dim.x,
      fieldName: 'date',
      accessor: (row, _) => DateTime.parse(row['date'] as String).difference(_firstSunday).inMinutes / (24 * 60),
      scale: const ScaleSpec(nice: false, tickMethod: LineIntervalTicks(7)),
    ),
    yField('value', scale: const ScaleSpec(domains: [-10, 50], interval: 10)),
  ];
  final condition = Encoder<Map<String, Object?>>.of(
    dim: Dim.style,
    fieldName: 'condition',
    accessor: (row, _) => (row['condition'] as String).trim(),
    scale: const ScaleSpec(domains: _conditions, type: ScaleType.ordinal, ranges: _colors),
  );
  return ChartOption(
    padding: linePadding,
    theme: lineTheme,
    legend: Legend(
      maxWidth: null,
      margin: const EdgeInsets.only(bottom: 12),
      icon: ShapeSpec.rect,
      itemBuilder: DefaultLegendItemBuilder(
        iconSize: const Size(8, 2),
        iconStyle: (key, _) => PaintStyle.fill(fillColor: _colors[_conditions.indexOf(key.value as String)]),
      ),
    ),
    coord: [lineAxes('date', 'value', xFormat: _weekLabel, xGrid: true)],
    marks: [
      LineMark<Map<String, Object?>>(
        lineStyle: const StepLineStyle.after(),
        encoders: [
          ...positions,
          condition,
          Encoder.valueOf(dim: Dim.width, value: 1.5),
          Encoder.valueOf(dim: Dim.series, value: lineBlue),
        ],
        dataProvider: provider,
      ),
      PointMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(
            dim: Dim.x,
            accessor: (row, _) => 1,
            scale: const ScaleSpec(nice: false, tickMethod: LineIntervalTicks(7)),
          ),
          positions.last,
          seriesField('condition'),
          Encoder.valueOf(dim: Dim.style, value: PaintStyle.empty),
        ],
        dataProvider: ConstDataProvider([
          for (final condition in _conditions) {'condition': condition, 'value': 0},
        ]),
      ),
    ],
  );
}

String _weekLabel(Object? value) {
  final day = _firstSunday.add(Duration(days: (value as num).round()));
  return day.day == 1 ? monthNames[day.month - 1] : 'Sun ${day.day.toString().padLeft(2, '0')}';
}
