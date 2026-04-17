import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final contrastReverseExample = ExampleItem(
  '数据标签颜色反转',
  'assets/previews/components/label/contrast_reverse.png',
  sourceCode: exampleSources['components/label/contrast_reverse.dart']!,
  option: ChartOption(
    animation: AnimationSpec.none,
    legend: const Legend(
      icon: ShapeSpec.rect,
      maxWidth: null,
      vGap: 4,
      hGap: 10,
      itemBuilder: DefaultLegendItemBuilder(iconSize: Size(7, 7), itemGap: 4),
    ),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(
            title: AxisTitle('letter', align: Align.center),
            label: AxisLabel(interval: 0, padding: 4),
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY('frequency'),

            splitLine: SplitLine(dash: [2, 3]),
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        dataProvider: AssetDataProvider(asset: 'assets/data/antv/alphabet.json'),
        encoders: [
          xField('letter'),
          yField(
            'frequency',
            scale: const ScaleSpec(domains: [0, .12702], interval: .02, nice: false),
          ),
          styleField('letter', scale: const ScaleSpec(ranges: _palette)),
        ],
        label: DataLabel(
          text: (element) => LabelFormatters.ofDim(element, Dim.y, formatter: _percent),
          position: (_) => LabelPosition.inside,
          style: _contrast,
        ),
      ),
    ],
    interactions: [LegendFilter()],
  ),
);

String _percent(Object? value) => '${((value as num) * 100).round()}%';
const _palette = [
  Color(0xff3285f9),
  Color(0xff40c5c8),
  Color(0xfff39159),
  Color(0xffd687fe),
  Color(0xff7e6cfc),
  Color(0xff67c438),
  Color(0xffc09733),
  Color(0xfff48cd1),
  Color(0xff3197ae),
  Color(0xff36c86f),
  Color(0xffaabc22),
  Color(0xffb67ef8),
  Color(0xff2e83bd),
  Color(0xff43e076),
  Color(0xffd28b42),
  Color(0xffef7af5),
  Color(0xff605fd2),
  Color(0xffa9de2c),
  Color(0xffd2c219),
  Color(0xfff4a3e2),
];

LabelStyle _contrast(MarkElement element) {
  final fill = element.style.fillColor;
  final light = fill == null || fill.computeLuminance() > .179;
  return LabelStyle(
    textStyle: TextStyle(
      color: light ? const Color(0xff000000) : const Color(0xffffffff),
      fontSize: 11,
    ),
  );
}
