import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final spaceLayerExample = ExampleItem.of(
  '层叠容器',
  'assets/previews/views/space/space_layer.png',
  sourceCode: exampleSources['views/space/space_layer.dart']!,
  builder: (context) => LayoutBuilder(
    builder: (context, bounds) => Center(
      child: AspectRatio(
        aspectRatio: bounds.maxWidth < 500 ? 1.34 : 949 / 601,
        child: LayoutBuilder(
          builder: (context, chartBounds) => Chart(_chart(chartBounds.maxWidth / 949)),
        ),
      ),
    ),
  ),
);

const _letters = [
  'A',
  'B',
  'C',
  'D',
  'E',
  'F',
  'G',
  'H',
  'I',
  'J',
  'K',
  'L',
  'M',
  'N',
  'O',
  'P',
  'Q',
  'R',
  'S',
  'T',
  'U',
  'V',
  'W',
  'X',
  'Y',
  'Z',
];
// 按字母顺序为柱形图、饼图和图例使用同一组颜色。
const _colors = [
  Color(0xff6054c8),
  Color(0xff5b5ccf),
  Color(0xff5564d5),
  Color(0xff4e6bda),
  Color(0xff4775de),
  Color(0xff407ee0),
  Color(0xff3987e1),
  Color(0xff3391e0),
  Color(0xff359adf),
  Color(0xff37a4dc),
  Color(0xff3aadd6),
  Color(0xff3cb6d1),
  Color(0xff3ebfc9),
  Color(0xff40c7c2),
  Color(0xff42cfb9),
  Color(0xff44d6b0),
  Color(0xff46dda5),
  Color(0xff48e39b),
  Color(0xff49e891),
  Color(0xff4aec87),
  Color(0xff4bf07c),
  Color(0xff4cf374),
  Color(0xff4cf56c),
  Color(0xff55f665),
  Color(0xff62f75e),
  Color(0xff70f65b),
];
const _byFrequency = [
  'E',
  'T',
  'A',
  'O',
  'I',
  'N',
  'S',
  'H',
  'R',
  'D',
  'L',
  'C',
  'U',
  'M',
  'W',
  'F',
  'G',
  'Y',
  'P',
  'B',
  'V',
  'K',
  'J',
  'X',
  'Q',
  'Z',
];

ChartOption _chart(double unit) {
  final data = ConstDataProvider<Map<String, Object?>>(
    const [],
    transform: [
      CustomTransform(
        (_) async => JsonDataProvider(
          await rootBundle.loadString('assets/data/antv/alphabet.json'),
        ).onBuildDataTable(),
      ),
    ],
  );
  final pieSize = (unit < .5 ? 272 : 329) * unit;
  const colors = ScaleSpec(domains: _letters, ranges: _colors);
  final letters = styleField<Map<String, Object?>>('letter', scale: colors);
  return ChartOption(
    padding: EdgeInsets.fromLTRB(35 * unit, 28 * unit, 34 * unit, 48 * unit),
    animation: AnimationSpec.none,
    theme: ChartTheme.light.copyWith(
      legendTextStyle: const LabelStyle(
        textStyle: TextStyle(fontSize: 10, color: Color(0xff41454a)),
      ),
    ),
    legend: Legend(
      icon: ShapeSpec.rect,
      maxWidth: null,
      offset: Offset(-10 * unit, 0),
      hGap: 6 + 13 * unit,
      vGap: 8 * unit,
      itemBuilder: const DefaultLegendItemBuilder(iconSize: Size.square(7), itemGap: 4),
      margin: EdgeInsets.only(bottom: 6 * unit),
    ),
    coord: [
      Cartesian(
        id: 'bars',
        axisStyles: [
          AxisSpec.ofX(
            title: const AxisTitle('letter', align: Align.center),
            label: AxisLabel(interval: unit < .5 ? 1 : 0, padding: 4),
          ),
          const AxisSpec.ofY(
            title: AxisTitle.ofY('frequency'),
            splitLine: SplitLine(dash: [2, 3]),
          ),
        ],
      ),
      Theta(id: 'pie', padding: EdgeInsets.zero, outerRadius: const Num.percent(.98)),
    ],
    composition: SpaceLayer(
      children: [
        LayerItem(child: CoordComposition('bars')),
        LayerItem(
          child: CoordComposition('pie'),
          align: Gravity.rightTop,
          margin: EdgeInsets.only(top: 4 * unit, right: 21 * unit),
          width: SizeParams.exactly(pieSize),
          height: SizeParams.exactly(pieSize),
        ),
      ],
    ),
    marks: [
      IntervalMark<Map<String, Object?>>(
        coordId: 'bars',
        dataProvider: data,
        encoders: [
          xField('letter', scale: const ScaleSpec(domains: _byFrequency)),
          yField(
            'frequency',
            scale: const ScaleSpec(domains: [0, .12702], interval: .02, nice: false),
          ),
          letters,
        ],
      ),
      IntervalMark<Map<String, Object?>>(
        coordId: 'pie',
        dataProvider: data,
        encoders: [
          yField('frequency', scale: const ScaleSpec(nice: false)),
          letters,
        ],
        transforms: const [StackMarkTransform(groupBy: [])],
      ),
    ],
    interactions: [LegendFilter(enableHover: false), TooltipInteraction(shared: false)],
  );
}
