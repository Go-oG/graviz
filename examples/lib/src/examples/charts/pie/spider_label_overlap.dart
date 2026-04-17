import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final spiderLabelOverlapExample = ExampleItem(
  '调整蜘蛛布局',
  'assets/previews/charts/pie/spider_label_overlap.png',
  sourceCode: exampleSources['charts/pie/spider_label_overlap.dart']!,
  option: ChartOption(
    marks: [
      IntervalMark<Map<String, Object>>(
        clip: false,
        encoders: [
          yField('value', scale: pieValueScale),
          styleField(
            'type',
            scale: const ScaleSpec(ranges: [...pieColors, Color(0xff81c653), Color(0xffba9747), Color(0xfff18dcb), Color(0xff5095b4), Color(0xff65c77e)]),
          ),
          Encoder.of(dim: Dim.label, accessor: (row, _) => "${row['type']} (${row['value']})"),
        ],
        dataProvider: ConstDataProvider(_socialMediaData),
        label: DataLabel(
          position: constant(LabelPosition.outside),
          ignoreViewportClip: true,
          labelLine: const PaintStyle.stroke(strokeColor: Color(0xff9a9b9f)),
          transform: const SpiderLabelLayout(mode: SpiderLabelMode.routedColumn, radialLength: 24, maxRoutingWidth: 12, maxTurnAngle: 85),
          style: (element) => LabelStyle(
            textStyle: TextStyle(
              fontFamily: 'NotoSansSC',
              color: const Color(0xff6d6e73),
              fontSize: (element.coord?.width ?? 0) < 520 ? 10.5 : 16,
              height: 1.15,
            ),
          ),
        ),
        transforms: const [pieStack],
      ),
    ],
    coord: [Theta(padding: const EdgeInsets.symmetric(horizontal: 92, vertical: 16), axisStyles: pieAxes)],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  ),
);

const _socialMediaData = [
  {'type': '微博', 'value': 93.33},
  {'type': '其他', 'value': 6.67},
  {'type': '论坛', 'value': 4.77},
  {'type': '网站', 'value': 1.44},
  {'type': '微信', 'value': 1.12},
  {'type': '客户端', 'value': 1.05},
  {'type': '新闻', 'value': 0.81},
  {'type': '视频', 'value': 0.39},
  {'type': '博客', 'value': 0.37},
  {'type': '报刊', 'value': 0.17},
];
