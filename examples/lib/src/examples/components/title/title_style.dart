import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final titleStyleExample = ExampleItem(
  '标题样式',
  'assets/previews/components/title/title_style.webp',
  sourceCode: exampleSources['components/title/title_style.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    animation: AnimationSpec.none,
    title: const ChartTitle(
      show: true,
      margin: EdgeInsets.fromLTRB(20, 14, 20, 10),
      align: Align.end,
      textAlign: Align.end,
      text: 'Sold by genre, sorted by sold',
      subText: 'It shows the sales volume of genre, sored by sold.',
      gap: 5,
      textStyle: LabelStyle(
        textStyle: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xff262b30)),
      ),
      subTextStyle: LabelStyle(
        textStyle: TextStyle(
          color: Color(0xffd95318),
          fontSize: 12,
          fontStyle: FontStyle.italic,
          shadows: [Shadow(color: Color(0xffffec80), blurRadius: 5)],
        ),
      ),
    ),
    legend: const Legend(margin: EdgeInsets.only(bottom: 12), icon: ShapeSpec.rect, maxWidth: null),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(title: AxisTitle('genre', align: Align.center)),
          AxisSpec.ofY(
            title: AxisTitle.ofY('sold'),
            splitLine: SplitLine(dash: [2, 3]),
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        dataProvider: ConstDataProvider(const [
          {'genre': 'Sports', 'sold': 0},
          {'genre': 'Strategy', 'sold': 115},
          {'genre': 'Action', 'sold': 120},
          {'genre': 'Shooter', 'sold': 350},
          {'genre': 'Other', 'sold': 150},
        ]),
        encoders: [
          xField('genre'),
          yField('sold', scale: const ScaleSpec(domains: [0, 350], interval: 50, nice: false)),
          styleField(
            'genre',
            scale: const ScaleSpec(
              ranges: [
                Color(0xff2688f8),
                Color(0xff25c5c8),
                Color(0xfff39159),
                Color(0xffd687fe),
                Color(0xff7e6cfc),
              ],
            ),
          ),
          Encoder.valueOf(dim: Dim.minHeight, value: 50),
        ],
      ),
    ],
    interactions: [LegendFilter(), TooltipInteraction(shared: false)],
  ),
);
