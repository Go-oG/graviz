import 'package:flutter/painting.dart';

import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final baseExample = _build();

ExampleItem _build() {
  final dp = ConstDataProvider([
    {"year": "1991", "value": 3},
    {"year": "1992", "value": 4},
    {"year": "1993", "value": 3.5},
    {"year": "1994", "value": 5},
    {"year": "1995", "value": 4.9},
    {"year": "1996", "value": 6},
    {"year": "1997", "value": 7},
    {"year": "1998", "value": 9},
    {"year": "1999", "value": 13},
  ]);
  final encoders = <Encoder<Map<String, Object?>>>[
    xField('year'),
    yField('value', scale: const ScaleSpec(domains: [0, 14], interval: 2)),
  ];

  return ExampleItem(
    "基础折线图",
    'assets/previews/charts/line/base.png',
    sourceCode: exampleSources['charts/line/base.dart']!,
    option: ChartOption(
      padding: linePadding,
      theme: lineTheme,
      coord: [lineAxes('year', 'value')],
      marks: [
        LineMark<Map<String, Object?>>(encoders: encoders, dataProvider: dp),
        PointMark<Map<String, Object?>>(
          encoders: [
            ...encoders,
            Encoder.valueOf(dim: Dim.width, value: 6),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle(fillColor: Color(0xFFFFFFFF), strokeColor: lineBlue),
            ),
          ],
          dataProvider: dp,
          label: DataLabel.of(dim: Dim.y, formater: (value) => value.toString()),
        ),
      ],
    ),
  );
}
