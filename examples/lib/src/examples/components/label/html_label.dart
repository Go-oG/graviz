import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final htmlLabelExample = ExampleItem(
  'HTML标签',
  'assets/previews/components/label/html_label.png',
  sourceCode: exampleSources['components/label/html_label.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.only(top: 8),
    animation: AnimationSpec.none,
    legend: const Legend(show: false),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(title: AxisTitle('repo', align: Align.center)),
          AxisSpec.ofY(
            title: AxisTitle.ofY('star'),
            label: AxisLabel(formatter: _count),
            splitLine: SplitLine(dash: [2, 3]),
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        dataProvider: ConstDataProvider(const [
          {'repo': 'G', 'star': 918},
          {'repo': 'G2', 'star': 11688},
          {'repo': 'G6', 'star': 10045},
          {'repo': 'L7', 'star': 3125},
          {'repo': 'F2', 'star': 7820},
          {'repo': 'S2', 'star': 1231},
          {'repo': 'X6', 'star': 4755},
        ]),
        encoders: [
          xField('repo'),
          yField('star', scale: const ScaleSpec(domains: [0, 12000], nice: false, interval: 2000)),
          styleField(
            'repo',
            scale: const ScaleSpec(
              ranges: [
                Color(0xff3285f9),
                Color(0xff40c5c8),
                Color(0xfff39159),
                Color(0xffd687fe),
                Color(0xff7e6cfc),
                Color(0xff67c438),
                Color(0xffc09733),
              ],
            ),
          ),
        ],
        label: DataLabel(
          position: (_) => LabelPosition.top,
          ignoreViewportClip: true,
          text: _label,
        ),
      ),
    ],
    interactions: const [],
  ),
);

// 用两个带独立样式的 LabelItem 排版仓库名和星标数。
LabelData _label(MarkElement element) {
  final datum = (element as LeafElement).datum;
  final name = '${datum.rowDimData(Dim.x)} : ';
  final value = '${datum.rowDimData(Dim.y)}';
  const nameStyle = TextStyle(fontSize: 13, color: Color(0xff505050));
  const valueStyle = TextStyle(fontSize: 13, color: Color(0xff9a68fa));
  return LabelData([
    LabelItem(
      name,
      offset: Offset(-_width(value, valueStyle) / 2, 0),
      style: const LabelStyle(textStyle: nameStyle),
    ),
    LabelItem(
      value,
      offset: Offset(_width(name, nameStyle) / 2, 0),
      style: const LabelStyle(textStyle: valueStyle),
    ),
  ]);
}

double _width(String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

String _count(Object? value) => (value as num).toStringAsFixed(0);
