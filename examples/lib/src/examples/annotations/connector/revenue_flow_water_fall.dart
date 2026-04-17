import 'package:material_ui/material_ui.dart' hide Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final revenueFlowWaterFallExample = _revenueFlowWaterFall();

ExampleItem _revenueFlowWaterFall() {
  const data = [
    {'x': 'Start', 'value': 23000000, 'start': 0, 'end': 23000000, 'kind': 'total'},
    {'x': 'Jan', 'value': 2200000, 'start': 23000000, 'end': 25200000, 'kind': 'positive'},
    {'x': 'Feb', 'value': -4600000, 'start': 25200000, 'end': 20600000, 'kind': 'negative'},
    {'x': 'Mar', 'value': -9100000, 'start': 20600000, 'end': 11500000, 'kind': 'negative'},
    {'x': 'Apr', 'value': 3700000, 'start': 11500000, 'end': 15200000, 'kind': 'positive'},
    {'x': 'May', 'value': -2100000, 'start': 15200000, 'end': 13100000, 'kind': 'negative'},
    {'x': 'Jun', 'value': 5300000, 'start': 13100000, 'end': 18400000, 'kind': 'positive'},
    {'x': 'Jul', 'value': 3100000, 'start': 18400000, 'end': 21500000, 'kind': 'positive'},
    {'x': 'Aug', 'value': -1500000, 'start': 21500000, 'end': 20000000, 'kind': 'negative'},
    {'x': 'Sep', 'value': 4200000, 'start': 20000000, 'end': 24200000, 'kind': 'positive'},
    {'x': 'Oct', 'value': 5300000, 'start': 24200000, 'end': 29500000, 'kind': 'positive'},
    {'x': 'Nov', 'value': -1500000, 'start': 29500000, 'end': 28000000, 'kind': 'negative'},
    {'x': 'Dec', 'value': 5100000, 'start': 28000000, 'end': 33100000, 'kind': 'positive'},
    {'x': 'End', 'value': 33100000, 'start': 0, 'end': 33100000, 'kind': 'total'},
  ];
  final bars = ConstDataProvider<Map<String, Object?>>(data);

  return ExampleItem(
    '线标记的瀑布图',
    'assets/previews/annotations/connector/revenue_flow_water_fall.png',
    sourceCode: exampleSources['annotations/connector/revenue_flow_water_fall.dart']!,
    option: ChartOption(
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 16),
      coord: [shared.waterfallCoord()],
      marks: [
        LinkMark<Map<String, Object?>>(
          encoders: [
            Encoder.of(dim: Dim.x, accessor: (e, _) => [e['from'], e['to']]),
            Encoder.of(dim: Dim.y, accessor: (e, _) => e['value']),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle.stroke(strokeColor: Color(0xff697474)),
            ),
          ],
          dataProvider: ConstDataProvider(shared.buildLinks(data)),
        ),
        shared.waterfallIntervals(bars),
      ],
      toolTip: shared.waterfallTooltip(),
      interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
    ),
  );
}
