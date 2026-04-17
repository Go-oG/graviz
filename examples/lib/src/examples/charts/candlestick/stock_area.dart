import 'package:material_ui/material_ui.dart' hide Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final stockAreaExample = ExampleItem(
  'k线图和范围区域图',
  'assets/previews/charts/candlestick/stock_area.png',
  sourceCode: exampleSources['charts/candlestick/stock_area.dart']!,
  option: _kAndArea(),
);

ChartOption _kAndArea() {
  final dataProvider = shared.stockDataProvider(
    'assets/data/alipay/stock-03.json',
    dateField: 'date',
  );
  return ChartOption(
    marks: [
      AreaMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(dim: Dim.x, fieldName: 'date', accessor: (e, _) => e['date']),
          Encoder.of(dim: Dim.y, fieldName: 'range', accessor: (e, _) => e['range']),
          Encoder.valueOf(
            dim: Dim.style,
            fieldName: '',
            value: const PaintStyle(fillColor: Color(0x4d64b5f6), strokeColor: Color(0x0064b5f6)),
          ),
        ],
        dataProvider: dataProvider,
        animation: AnimationSpec.none,
      ),
      shared.candlestickMark(
        dataProvider,
        xField: 'date',
        openField: 'start',
        highField: 'highest',
        lowField: 'lowest',
        closeField: 'end',
        trendField: 'trend',
      ),
      LineMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(dim: Dim.x, fieldName: 'date', accessor: (e, _) => e['date']),
          Encoder.of(dim: Dim.y, fieldName: 'mean', accessor: (e, _) => e['mean']),
          Encoder.valueOf(
            dim: Dim.style,
            fieldName: '',
            value: const PaintStyle.stroke(strokeColor: Color(0xfffacc14), strokeWidth: 2),
          ),
        ],
        dataProvider: dataProvider,
      ),
    ],
    coord: [shared.stockCoord()],
    interactions: [ElementHighlight(), TooltipInteraction(shared: true, crosshairs: true)],
    toolTip: Tooltip(confine: true),
  );
}
