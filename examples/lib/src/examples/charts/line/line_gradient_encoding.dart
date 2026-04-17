import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

const _colors = [
  Color(0xFF30123B),
  Color(0xFF4662D8),
  Color(0xFF23B6DB),
  Color(0xFF40F387),
  Color(0xFFA4FC3C),
  Color(0xFFF4D438),
  Color(0xFFFC8824),
  Color(0xFFD73506),
  Color(0xFF7A0403),
];

final lineGradientEncodingExample = ExampleItem(
  '颜色编码折线图',
  'assets/previews/charts/line/line_gradient_encoding.png',
  sourceCode: exampleSources['charts/line/line_gradient_encoding.dart']!,
  option: ChartOption(
    padding: linePadding,
    theme: lineTheme,
    legend: lineColorLegend(
      'value',
      range: const LegendRange(min: 43.5, max: 67.1, gradient: LinearGradient(colors: _colors)),
    ),
    coord: [lineAxes('date', 'value', xFormat: calendarQuarter, xGrid: true)],
    marks: [
      LineMark<Map<String, Object?>>(
        lineStyle: const StepLineStyle.after(),
        encoders: [
          calendarX<Map<String, Object?>>((row) => DateTime.parse(row['date'] as String), months: 3),
          yField('value', scale: const ScaleSpec(domains: [40, 70], interval: 5)),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(
              strokeWidth: 1.5,
              strokeGradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: _colors,
                stops: [0.117, 0.215, 0.313, 0.412, 0.51, 0.608, 0.707, 0.805, 0.903],
              ),
            ),
          ),
        ],
        dataProvider: AssetDataProvider(asset: 'assets/data/antv/temperatures2.json'),
      ),
    ],
  ),
);
