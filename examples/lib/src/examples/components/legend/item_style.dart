import 'package:flutter/widgets.dart' hide Align, Animation;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final itemStyleExample = ExampleItem(
  '图例项样式',
  'assets/previews/components/legend/item_style.png',
  sourceCode: exampleSources['components/legend/item_style.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
    animation: AnimationSpec.none,
    legend: Legend(
      maxWidth: 540,
      itemBuilder: const _StyledItem(),
      valueFun: (key) => _sales[key.value],
      hGap: 8,
      vGap: 5,
      margin: const EdgeInsets.only(bottom: 46),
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
          {'genre': 'Sports', 'sold': 50},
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

const _sales = {'Sports': 50, 'Strategy': 115, 'Action': 120, 'Shooter': 350, 'Other': 150};

class _StyledItem implements LegendItemBuilder {
  const _StyledItem();

  @override
  Widget build(BuildContext context, LegendItemContext details) {
    final color = details.item.style.fillColor ?? const Color(0xffaaaaaa);
    final marker = switch (details.item.displayName) {
      'Sports' => '⋈',
      'Strategy' => '∿',
      'Action' => '⌟',
      'Shooter' => '▪',
      _ => '○',
    };
    return Opacity(
      opacity: details.selected ? 1 : .4,
      child: Container(
        width: 120,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        color: color.withValues(alpha: .2),
        child: Row(
          children: [
            Text(marker, style: TextStyle(color: color, fontSize: 13)),
            const SizedBox(width: 5),
            Text(
              details.item.displayName,
              style: const TextStyle(color: Color(0xffff241c), fontSize: 12),
            ),
            const Spacer(),
            Text(
              details.item.displayValue ?? '',
              style: const TextStyle(color: Color(0xff606060), fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
