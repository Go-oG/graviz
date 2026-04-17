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
          Encoder.of(
            dim: Dim.x,
            fieldName: "date",
            accessor: (datum, _) => datum["date"],
          ),
          Encoder.of(
            dim: Dim.y,
            fieldName: "range",
            accessor: (datum, _) => datum["range"],
          ),
          Encoder.of(
            dim: Dim.style,
            fieldName: "trend",
            accessor: (datum, _) => datum["trend"],
          ),
        ],
        dataProvider: AssetDataProvider(
          asset:
              'assets/data/alipay/stock-03.json',
        ),
        transforms: [],
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
  ),
);
