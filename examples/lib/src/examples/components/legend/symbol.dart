import 'package:flutter/widgets.dart' hide Align, Animation;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final symbolExample = ExampleItem(
  '自定义符号',
  'assets/previews/components/legend/symbol.png',
  sourceCode: exampleSources['components/legend/symbol.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
    animation: AnimationSpec.none,
    legend: const Legend(
      margin: EdgeInsets.only(bottom: 12),
      maxWidth: null,
      icon: RectShapeSpec.radius(Corner.all(2)),
      itemBuilder: DefaultLegendItemBuilder(iconSize: Size.square(8), itemGap: 6),
    ),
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
          {'genre': 'Sports', 'sold': 275},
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
        ],
      ),
    ],
    interactions: [LegendFilter(enableHover: false)],
  ),
);
