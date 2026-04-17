import 'package:flutter/widgets.dart' hide Align, Animation;
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final tooltipRenderExample = ExampleItem(
  '自定义渲染内容',
  'assets/previews/components/tooltip/tooltip_render.gif',
  sourceCode: exampleSources['components/tooltip/tooltip_render.dart']!,
  option: _chart(),
);

ChartOption _chart() {
  final mark = IntervalMark<Map<String, Object?>>(
    dataProvider: AssetDataProvider(
      asset: 'assets/data/antv/alphabet.json',
      transform: [
        SortTransform<Map<String, Object?>>(
          (a, b) => (b['frequency'] as num).compareTo(a['frequency'] as num),
        ),
      ],
    ),
    encoders: [
      xField('letter'),
      yField('frequency', scale: const ScaleSpec(domains: [0, .12702], nice: false, interval: .02)),
      Encoder.valueOf(
        dim: Dim.style,
        value: const PaintStyle.fill(fillColor: Color(0xff3285f9)),
      ),
    ],
  );
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
    animation: AnimationSpec.none,
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(label: AxisLabel(interval: 0, padding: 4)),
          AxisSpec.ofY(
            title: AxisTitle.ofY('frequency'),

            splitLine: SplitLine(dash: [2, 3]),
          ),
        ],
      ),
    ],
    marks: [mark],
    toolTip: _customTooltip(),
    interactions: [TooltipInteraction(shared: false, clickLock: true)],
  );
}

Tooltip _customTooltip() => Tooltip(
  title: '',
  minWidth: 300,
  transitionDuration: Duration.zero,
  padding: const EdgeInsets.all(12),
  decoration: const BoxDecoration(
    color: Color(0xfff2f2f2),
    borderRadius: BorderRadius.all(Radius.circular(10)),
    boxShadow: [BoxShadow(color: Color(0x22000000), offset: Offset(0, 4), blurRadius: 7)],
  ),
  item: const FieldTooltipItemSpec(valueDim: Dim.y, titleDim: Dim.y),
  itemBuilder: (item, _) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        'Letter: ${item.element.datum.rowDimData(Dim.x)}',
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
      ),
      const SizedBox(height: 6),
      const Text('name: frequency', style: TextStyle(color: Color(0xff666666))),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('value: ', style: TextStyle(color: Color(0xff666666))),
          ColoredBox(
            color: const Color(0xff3285f9),
            child: SizedBox(width: (item.value as num) * 1000, height: 10),
          ),
          const SizedBox(width: 5),
          Text(item.desc, style: const TextStyle(color: Color(0xff666666))),
        ],
      ),
    ],
  ),
);
