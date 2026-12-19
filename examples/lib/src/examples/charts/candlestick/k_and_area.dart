import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final kAndAreaExample = ExampleItem(
  "K 线图与范围区域图",
  'assets/previews/charts/candlestick/k_and_area.png',
  sourceCode: exampleSources['charts/candlestick/k_and_area.dart']!,
  option: ChartOption(
    marks: [
      AreaMark<Map<String, Object?>>(
        encoders: [
          xOf((datum) => datum["date"], fieldName: "date"),
          yOf((datum) => datum["range"], fieldName: "range"),
          styleOf((datum) => datum["trend"], fieldName: "trend"),
        ],
        dataProvider: AssetDataProvider(
          asset:
              'assets/data/alipay/stock-03.json',
        ),
        transforms: [],
      ),
    ],
    interactions: Interactions.basic(),
  ),
);
