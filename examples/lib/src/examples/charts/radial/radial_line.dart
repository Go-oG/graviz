import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart' hide Align, Stack;

import '../../../data/radials_data.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final radialLineExample = ExampleItem(
  "径向条形图",
  'assets/previews/charts/radial/radial_line.png',
  sourceCode: exampleSources['charts/radial/radial_line.dart']!,
  option: _build(),
);

const _blue = Color(0xFF2289FF);
final _data = ConstDataProvider<Map<String, Object>>(RadialsData.radialLineTerms);

ChartOption _build({bool compact = false}) {
  return ChartOption(
    marks: [
      IntervalMark<Map<String, Object>>(
        encoders: [
          ..._radialLineEncoders(),
          Encoder.valueOf(dim: Dim.style, value: _blue),
          Encoder.valueOf(dim: Dim.height, value: 1.5),
        ],
        dataProvider: _data,
      ),
      PointMark<Map<String, Object>>(
        encoders: [
          ..._radialLineEncoders(),
          Encoder.valueOf(dim: Dim.shape, value: ShapeSpec.circle),
          Encoder.valueOf(dim: Dim.width, value: 10),
          Encoder.valueOf(dim: Dim.height, value: 10),
          Encoder.valueOf(dim: Dim.style, value: _blue),
        ],
        dataProvider: _data,
      ),
      TextMark.of(
        text: "Music",
        x: Num.percent(0.5),
        y: Num.percent(0.5),
        align: Alignment.center,
        style: LabelStyle(
          textStyle: TextStyle(fontSize: compact ? 18 : 32, color: radialTextColor, fontFamily: 'NotoSansSC'),
        ),
      ),
    ],
    coord: [
      Polar(
        innerRadius: Num.percent(compact ? 0.18 : 0.144),
        outerRadius: const Num.percent(0.708),
        sweepAngle: const Angle.degrees(300),
        axisStyles: [
          const AxisSpec.ofX(enable: false),
          AxisSpec.ofY(
            tick: null,
            label: radialBandLabels(fontSize: compact ? 12 : 15, maxWidth: compact ? 132 : null, showAll: !compact),
          ),
        ],
      ),
    ],
    toolTip: const Tooltip(
      item: FieldTooltipItemSpec(titleDim: Dim.y, valueDim: Dim.x),
    ),
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  );
}

List<Encoder<Map<String, Object>>> _radialLineEncoders() {
  return [
    Encoder.of(
      dim: Dim.y,
      accessor: (e, _) => e['term'],
      scale: const ScaleSpec(domains: RadialsData.radialLineTermDomains, innerPadding: 0.6, outerPadding: 0.2),
    ),
    Encoder.of(
      dim: Dim.x,
      accessor: (e, _) => e['count'],
      scale: const ScaleSpec(domains: [0, 10], splitCount: 5, nice: false),
    ),
  ];
}
