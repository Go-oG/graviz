import 'package:flutter/widgets.dart' hide Align, Animation;
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final tooltipStyleExample = ExampleItem(
  '自定义样式',
  'assets/previews/components/tooltip/tooltip_style.gif',
  sourceCode: exampleSources['components/tooltip/tooltip_style.dart']!,
  option: ChartOption(
    animation: AnimationSpec.none,
    legend: const Legend(maxWidth: null, icon: ShapeSpec.rect, hGap: 9, vGap: 4),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(title: AxisTitle('state', align: Align.center)),
          AxisSpec.ofY(
            title: AxisTitle.ofY('population'),
            label: AxisLabel(formatter: _millions),
            splitLine: SplitLine(dash: [2, 3]),
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/f129b517-158d-41a9-83a3-3294d639b39e.csv',
          transform: [
            FilterTransform((row) => _states.contains(row['state'])),
            SortTransform((a, b) {
              final stateOrder = _states
                  .indexOf(a['state'].toString())
                  .compareTo(_states.indexOf(b['state'].toString()));
              if (stateOrder != 0) return stateOrder;
              return _ageGroups
                  .indexOf(a['age'].toString())
                  .compareTo(_ageGroups.indexOf(b['age'].toString()));
            }),
          ],
        ),
        encoders: [
          xField('state', scale: const ScaleSpec(domains: _states, innerPadding: .12)),
          yField(
            'population',
            scale: const ScaleSpec(domains: [0, 6000000], nice: false, interval: 1000000),
          ),
          styleField(
            'age',
            scale: const ScaleSpec(
              domains: _ageGroups,
              ranges: [
                Color(0xff2688f8),
                Color(0xff25c5c8),
                Color(0xfff39159),
                Color(0xffd687fe),
                Color(0xff7e6cfc),
                Color(0xff67c438),
                Color(0xffc09733),
                Color(0xfff48cd1),
                Color(0xff3197ae),
              ],
            ),
          ),
        ],
        transforms: const [DodgeTransform()],
      ),
    ],
    toolTip: Tooltip(
      padding: const EdgeInsets.all(9),
      decoration: const BoxDecoration(
        color: Color(0xffeeeeee),
        borderRadius: BorderRadius.all(Radius.circular(4)),
        boxShadow: [BoxShadow(color: Color(0x22000000), blurRadius: 7, offset: Offset(2, 4))],
      ),
      titleStyle: const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: Color(0xff646464),
      ),
      item: TooltipItemSpec.mapper((context, view, element, tooltip) {
        final leaf = element as LeafElement;
        final row = leaf.datum.origin as Map<String, Object?>;
        return TooltipItem(
          title: row['age'].toString(),
          desc: row['population'].toString(),
          value: row['population'],
          style: leaf.style,
          shape: ShapeSpec.rect,
          markIndex: leaf.datum.markIndex,
          element: leaf,
          titleStyle: tooltip.getItemTitleStyle(context),
          descStyle: tooltip.getItemDescStyle(context),
        );
      }),
      itemBuilder: (item, _) => Container(
        width: 176,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: const BoxDecoration(
          color: Color(0xffcccccc),
          borderRadius: BorderRadius.all(Radius.circular(3)),
        ),
        child: Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: item.style.pickColor,
                borderRadius: BorderRadius.circular(2),
              ),
              child: const SizedBox.square(dimension: 12),
            ),
            const SizedBox(width: 5),
            Expanded(child: Text(item.title)),
            Text(item.desc, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    ),
    interactions: [
      LegendFilter(enableHover: false),
      TooltipInteraction(shared: true, clickLock: true),
    ],
  ),
);

const _ageGroups = ['<10', '10-19', '20-29', '30-39', '40-49', '50-59', '60-69', '70-79', '≥80'];
const _states = ['CA', 'TX', 'NY', 'FL', 'PA', 'IL'];

String _millions(Object? value) => value == 0 ? '0' : '${(value as num) ~/ 1000000}M';
