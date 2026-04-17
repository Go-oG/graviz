import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final kAndColumnExample = ExampleItem(
  "K 线图与柱状图",
  'assets/previews/charts/candlestick/k_and_column.png',
  sourceCode: exampleSources['charts/candlestick/k_and_column.dart']!,
  option: ChartOption(
    marks: [
      LineMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(
            dim: Dim.x,
            fieldName: "time",
            accessor: (datum, _) => datum["time"],
          ),
          Encoder.of(
            dim: Dim.y,
            fieldName: "volumn",
            accessor: (datum, _) => datum["volumn"],
          ),
        ],
        dataProvider: AssetDataProvider(
          asset:
              'assets/data/alipay/candle-sticks.json',
        ),
        transforms: [],
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
  ),
);
