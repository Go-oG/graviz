import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final categoryExample = ExampleItem.of(
  '自定义图例标签',
  'assets/previews/components/legend/category.png',
  sourceCode: exampleSources['components/legend/category.dart']!,
  builder: (context) => LayoutBuilder(
    builder: (context, constraints) {
      final pageSize = ((constraints.maxWidth - 90) ~/ 84).clamp(1, 9);
      return Chart(_options[pageSize - 1]);
    },
  ),
);

const _apps = [
  '抖音',
  '快手',
  '小米',
  '微信',
  'Keep',
  'Chrome',
  'QQ',
  '优酷',
  '百度地图',
  '腾讯视频',
  '哔哩哔哩',
  'Word',
  'Excel',
  'PowerPoint',
  '腾讯会议',
  '网易云音乐',
  'Safari',
  '地图',
  'Docker',
  'VSCode',
  '百度网盘',
  '印象笔记',
];
const _values = [
  .21,
  .95,
  .79,
  .055,
  .91,
  .97,
  .32,
  .087,
  .66,
  .658,
  .342,
  .846,
  .385,
  .422,
  .901,
  .97,
  .834,
  .438,
  .274,
  .638,
  .759,
  .647,
];

final _options = List.generate(9, (index) {
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(18, 22, 18, 8),
    animation: AnimationSpec.none,
    legend: Legend(
      layout: LegendLayout.paged,
      pageSize: index + 1,
      pager: const DefaultLegendPager(
        previousIcon: LegendPageIcon(icon: Text('◀')),
        nextIcon: LegendPageIcon(icon: Text('▶')),
      ),
      maxWidth: null,
      hGap: 7,
      vGap: 5,
      itemBuilder: const _AppLegendItem(),
    ),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(
            label: AxisLabel(
              interval: 0,
              rotate: Angle.degrees(90),
              style: LabelStyle(
                textStyle: TextStyle(
                  fontFamily: 'NotoSansSC',
                  fontSize: 10,
                  color: Color(0xff777777),
                ),
              ),
            ),
          ),
          AxisSpec.ofY(splitLine: SplitLine(dash: [2, 3])),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        dataProvider: ConstDataProvider([
          for (final (index, name) in _apps.indexed) {'app': name, 'value': _values[index]},
        ]),
        encoders: [
          xField('app'),
          yField('value', scale: const ScaleSpec(domains: [0, 1], interval: .2, nice: false)),
          styleField(
            'app',
            scale: const ScaleSpec(
              ranges: [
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
              ],
            ),
          ),
        ],
      ),
    ],
    interactions: [LegendFilter(enableHover: false)],
  );
});

class _AppLegendItem implements LegendItemBuilder {
  const _AppLegendItem();

  @override
  Widget build(BuildContext context, LegendItemContext details) {
    final name = details.item.displayName;
    return Opacity(
      opacity: details.selected ? 1 : .4,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/images/components/legend/${_apps.indexOf(name)}.png',
            width: 28,
            height: 28,
          ),
          const SizedBox(width: 5),
          Text(name, style: const TextStyle(fontFamily: 'NotoSansSC', fontSize: 10)),
        ],
      ),
    );
  }
}
