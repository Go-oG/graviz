import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final donutRoseExample = ExampleItem(
  "南丁格尔玫瑰环图",
  'assets/previews/charts/rose/donut_rose.png',
  sourceCode: exampleSources['charts/rose/donut_rose.dart']!,
  option: _build(),
);

ChartOption _build() {
  return ChartOption(
    marks: [
      IntervalMark<Map<String, Object>>(
        expectedStyleType: StyleType.both,
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (e, _) => e['year'], scale: const ScaleSpec(innerPadding: 0)),
          Encoder.of(dim: Dim.y, accessor: (e, _) => e['population'], scale: const ScaleSpec(nice: false)),
          Encoder.of(
            dim: Dim.style,
            accessor: (e, _) => e['year'],
            scale: ScaleSpec(ranges: rosePalette.map(roseBorderedFill).toList()),
          ),
        ],
        dataProvider: ConstDataProvider(_values),
      ),
    ],
    coord: [
      Polar(
        centerX: const Num.percent(0.48),
        centerY: const Num.percent(0.525),
        innerRadius: const Num.percent(0.21),
        outerRadius: const Num.percent(1.02),
        padding: EdgeInsets.zero,
        axisStyles: roseHiddenAxes,
      ),
    ],
    legend: const Legend(
      position: Position.right,
      direction: AxisDir.vertical,
      align: Align.center,
      icon: ShapeSpec.rect,
      maxWidth: 60,
      maxHeight: null,
      vGap: 7,
      margin: EdgeInsets.only(left: 8, right: 86),
      offset: Offset(0, 15),
    ),
    theme: roseTheme,
  );
}

List<Map<String, Object>> _values = [
  {"year": "2001", "population": 41.8},
  {"year": "2002", "population": 38},
  {"year": "2003", "population": 33.7},
  {"year": "2004", "population": 30.7},
  {"year": "2005", "population": 25.8},
  {"year": "2006", "population": 31.7},
  {"year": "2007", "population": 33},
  {"year": "2008", "population": 46},
  {"year": "2009", "population": 38.3},
  {"year": "2010", "population": 28},
  {"year": "2011", "population": 42.5},
  {"year": "2012", "population": 30.3},
];
