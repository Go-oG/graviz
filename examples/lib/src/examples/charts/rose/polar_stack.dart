import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final polarStackExample = ExampleItem(
  "极坐标下的层叠柱状图",
  'assets/previews/charts/rose/polar_stack.png',
  sourceCode: exampleSources['charts/rose/polar_stack.dart']!,
  option: _build(),
);

ChartOption _build() {
  return ChartOption(
    marks: [
      IntervalMark<Map<String, Object?>>(
        expectedStyleType: StyleType.both,
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (e, _) => e['year'], scale: const ScaleSpec(innerPadding: 0)),
          Encoder.of(dim: Dim.y, accessor: (e, _) => e['count'], scale: const ScaleSpec(nice: false, splitCount: 4)),
          Encoder.of(
            dim: Dim.style,
            accessor: (e, _) => e['难民类型'],
            scale: ScaleSpec(ranges: rosePalette.take(3).map(roseBorderedFill).toList()),
          ),
        ],
        dataProvider: ConstDataProvider(
          _values2,
          transform: [
            FoldTransform({"类型 A", "类型 B", "类型 C"}, key: "难民类型", value: "count"),
          ],
        ),
        transforms: const [StackMarkTransform()],
      ),
    ],
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 60),
    coord: [
      Polar(
        centerX: const Num.percent(0.475),
        innerRadius: const Num.percent(0.095),
        outerRadius: const Num.percent(0.94),
        axisStyles: const [
          roseSpokeAxis,
          AxisSpec.ofY(
            label: AxisLabel(inside: true, style: roseAxisText, padding: 4),
            tick: null,
            splitLine: roseGrid,
          ),
        ],
      ),
    ],
    legend: const Legend(position: Position.bottom, align: Align.center, icon: ShapeSpec.rect, margin: EdgeInsets.only(top: 12), offset: Offset(-10, -10)),
    theme: roseTheme,
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
  );
}

List<Map<String, Object>> _values2 = [
  {"year": "2000", "类型 A": 21, "类型 B": 16, "类型 C": 8},
  {"year": "2001", "类型 A": 25, "类型 B": 16, "类型 C": 8},
  {"year": "2002", "类型 A": 25, "类型 B": 15, "类型 C": 8},
  {"year": "2003", "类型 A": 25, "类型 B": 14, "类型 C": 7},
  {"year": "2004", "类型 A": 25, "类型 B": 14, "类型 C": 7},
  {"year": "2005", "类型 A": 24, "类型 B": 13, "类型 C": 8},
  {"year": "2006", "类型 A": 24, "类型 B": 14, "类型 C": 7},
  {"year": "2007", "类型 A": 26, "类型 B": 16, "类型 C": 7},
  {"year": "2008", "类型 A": 26, "类型 B": 15.2, "类型 C": 8},
  {"year": "2009", "类型 A": 27.1, "类型 B": 15.2, "类型 C": 10},
  {"year": "2010", "类型 A": 27.5, "类型 B": 15.4, "类型 C": 8},
  {"year": "2011", "类型 A": 26.4, "类型 B": 15.2, "类型 C": 9},
  {"year": "2012", "类型 A": 28.8, "类型 B": 15.4, "类型 C": 9},
  {"year": "2013", "类型 A": 33.3, "类型 B": 16.7, "类型 C": 12},
  {"year": "2014", "类型 A": 38.2, "类型 B": 19.5, "类型 C": 18},
];
