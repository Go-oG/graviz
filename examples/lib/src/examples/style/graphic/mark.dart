import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final markExample = ExampleItem(
  '配置图形样式',
  'assets/previews/style/graphic/mark.png',
  sourceCode: exampleSources['style/graphic/mark.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.fromLTRB(34, 14, 26, 14),
    legend: const Legend(show: false),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(
            title: AxisTitle('genre', align: Align.center, labelStyle: _axisTitle),
            label: AxisLabel(style: _axisLabel),
            tick: null,
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY('sold', labelStyle: _axisTitle),
            label: AxisLabel(style: _axisLabel),
            splitLine: SplitLine(dash: [3, 4]),
            tick: null,
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        dash: const [4, 5],
        corner: const Corner.all(2),
        shapeBuilder: (_, _, desc) => RectShape.fromRRect(
          RRect.fromRectAndRadius(desc.boundary.asRect, const Radius.circular(2)),
          dash: desc.dash,
        ),
        dataProvider: ConstDataProvider(const [
          {'genre': 'Sports', 'sold': 30},
          {'genre': 'Strategy', 'sold': 115},
          {'genre': 'Action', 'sold': 120},
          {'genre': 'Shooter', 'sold': 350},
          {'genre': 'Other', 'sold': 150},
        ]),
        encoders: [
          xField('genre'),
          yField('sold', scale: const ScaleSpec(domains: [0, 350], nice: false, splitCount: 7)),
          Encoder.valueOf(dim: Dim.style, value: _barStyle),
        ],
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction()],
  ),
);

const _axisLabel = LabelStyle(
  textStyle: TextStyle(color: Color(0xff90969b), fontSize: 14, fontFamily: 'NotoSansSC'),
);

const _barStyle = PaintStyle(
  fillColor: Color(0xff90afbc),
  strokeColor: Color(0xff607d88),
  strokeWidth: 1.8,
  shadow: [BoxShadow(color: Color(0x77000000), blurRadius: 6, offset: Offset(4, 4))],
);

const _axisTitle = LabelStyle(
  textStyle: TextStyle(color: Color(0xff303030), fontSize: 13, fontFamily: 'NotoSansSC'),
);
