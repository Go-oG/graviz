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
          xOf((datum) => datum["Date"], fieldName: "Date"),
          yOf((datum) => datum["value"], fieldName: "value"),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/antv/aapl2.json',
        ),
        transforms: [],
      ),
    ],
    interactions: Interactions.basic(),
  ),
);
