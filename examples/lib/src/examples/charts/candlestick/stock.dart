import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final stockExample = ExampleItem(
  '股票图',
  'assets/previews/charts/candlestick/stock.png',
  sourceCode: exampleSources['charts/candlestick/stock.dart']!,
  option: _lineCandleStick(),
);

ChartOption _lineCandleStick() {
  return ChartOption(
    marks: [
      shared.candlestickMark(
        shared.stockDataProvider(
          'assets/data/antv/aapl2.json',
          dateField: 'Date',
        ),
        xField: 'date',
        openField: 'Open',
        highField: 'High',
        lowField: 'Low',
        closeField: 'Close',
      ),
    ],
    coord: [shared.stockCoord()],
    interactions: [ElementHighlight(), TooltipInteraction(shared: true, crosshairs: true)],
    toolTip: Tooltip(confine: true),
  );
}
