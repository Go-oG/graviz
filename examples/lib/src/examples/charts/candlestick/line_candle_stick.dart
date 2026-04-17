import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final lineCandleStickExample = ExampleItem(
  "股票图",
  'assets/previews/charts/candlestick/line_candle_stick.jpg',
  sourceCode: exampleSources['charts/candlestick/line_candle_stick.dart']!,
  option: ChartOption(
    marks: [
      LineMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(
            dim: Dim.x,
            fieldName: "Date",
            accessor: (datum, _) => datum["Date"],
          ),
          Encoder.of(
            dim: Dim.y,
            fieldName: "value",
            accessor: (datum, _) => datum["value"],
          ),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/antv/aapl2.json',
        ),
        transforms: [],
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
  ),
);
