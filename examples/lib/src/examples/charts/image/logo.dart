import 'dart:ui';

import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final logoExample = ExampleItem(
  "浏览器图标",
  'assets/previews/charts/image/logo.png',
  sourceCode: exampleSources['charts/image/logo.dart']!,
  option: _build(),
);

ChartOption _build() {
  final data = [
    {
      "name": 'Internet Explorer',
      "value": 26,
      "url": 'assets/images/charts/image/eOYRaLPOmkieVvjyjTzM.png',
    },
    {"name": 'Chrome', "value": 40, "url": 'assets/images/charts/image/dWJWRLWfpOEbwCyxmZwu.png'},
    {"name": 'Firefox', "value": 30, "url": 'assets/images/charts/image/ZEPeDluKmAoTioCABBTc.png'},
    {"name": 'Safari', "value": 24, "url": 'assets/images/charts/image/eZYhlLzqWLAYwOHQAXmc.png'},
    {"name": 'Opera', "value": 15, "url": 'assets/images/charts/image/vXiGOWCGZNKuVVpVYQAw.png'},
    {"name": 'Undetectable', "value": 8, "url": 'assets/images/charts/image/NjApYXminrnhBgOXyuaK.png'},
  ];
  final dp = ConstDataProvider(data);

  return ChartOption(
    marks: [
      LinkMark(
        dash: [2, 2],
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (e, _) => [e['name'], e['name']]),
          Encoder.of(dim: Dim.y, accessor: (e, _) => [0, e['value']]),
          Encoder.valueOf(
            dim: Dim.style,
            value: PaintStyle.stroke(strokeColor: Color(0xFFDFDFDF)),
          ),
        ],
        dataProvider: dp,
      ),
      LineMark(
        lineStyle: MonotoneXCurve(smooth: 0.5),
        encoders: [
          xField('name'),
          yField('value', scale: ScaleSpec(domains: [0, 50])),
          Encoder.valueOf(value: 0.5, dim: Dim.opacity),
        ],
        dataProvider: dp,
      ),

      PointMark(
        encoders: [
          xField('name'),
          yField('value'),
          Encoder.of(dim: Dim.shape, accessor: (e, _) => ImageShapeSpec.assets(e['url'])),
          Encoder.valueOf(value: 40, dim: Dim.width),
          Encoder.valueOf(value: 40, dim: Dim.height),
        ],
        dataProvider: dp,
      ),
    ],
  );
}
