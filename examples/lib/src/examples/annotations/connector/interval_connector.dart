import 'package:material_ui/material_ui.dart' hide Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final intervalConnectorExample = _intervalConnector();

ExampleItem _intervalConnector() {
  final bars = ConstDataProvider(_waterfallData);
  final links = ConstDataProvider(shared.buildLinks(_waterfallData));

  return ExampleItem(
    '链接线标注的瀑布图',
    'assets/previews/annotations/connector/interval_connector.png',
    sourceCode: exampleSources['annotations/connector/interval_connector.dart']!,
    option: ChartOption(
      padding: const EdgeInsets.fromLTRB(16, 58, 16, 16),
      coord: [shared.waterfallCoord(rotateLabels: true)],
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
          dataProvider: links,
          dash: const [4, 2],
        ),
        ConnectorMark<Map<String, Object?>>(
          encoders: [
            Encoder.of(dim: Dim.x, accessor: (e, _) => [e['from'], e['to']]),
            Encoder.of(dim: Dim.y, accessor: (e, _) => [e['start'], e['end']]),
            Encoder.of(dim: Dim.label, accessor: (e, _) => (e['end'] as num) - (e['start'] as num)),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle.stroke(strokeColor: Color(0xff697474)),
            ),
          ],
          dataProvider: ConstDataProvider([
            {
              'from': _waterfallData.first['x'],
              'to': _waterfallData.last['x'],
              'start': _waterfallData.first['end'],
              'end': _waterfallData.last['end'],
            },
          ]),
          connectLength1: 12,
          offsetY: 16,
          clip: false,
          tileCache: false,
          label: DataLabel(
            text: shared.labelText,
            style: (_) => shared.labelStyle,
            offset: (_) => const Offset(0, 14),
          ),
        ),
        shared.waterfallIntervals(bars),
      ],
      toolTip: shared.waterfallTooltip(),
      interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
    ),
  );
}

const List<Map<String, Object?>> _waterfallData = [
  {'x': 'Net Sales', 'value': 5085000, 'start': 0, 'end': 5085000, 'kind': 'total'},
  {'x': 'Cost of Sales', 'value': -1250450, 'start': 5085000, 'end': 3834550, 'kind': 'negative'},
  {
    'x': 'Operating Expenses',
    'value': -2350050,
    'start': 3834550,
    'end': 1484500,
    'kind': 'negative',
  },
  {'x': 'Other Income', 'value': 750000, 'start': 1484500, 'end': 2234500, 'kind': 'positive'},
  {
    'x': 'Extraordinary Gain',
    'value': -230050,
    'start': 2234500,
    'end': 2004450,
    'kind': 'negative',
  },
  {'x': 'Interest Expense', 'value': -500000, 'start': 2004450, 'end': 1504450, 'kind': 'negative'},
  {'x': 'Taxes', 'value': 490000, 'start': 1504450, 'end': 1994450, 'kind': 'positive'},
  {'x': 'Net Income', 'value': 1994450, 'start': 0, 'end': 1994450, 'kind': 'total'},
];
