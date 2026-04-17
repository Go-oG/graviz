import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

// TODO 实现有问题
final vennExample = ExampleItem(
  "韦恩图",
  'assets/previews/charts/venn/venn.png',
  sourceCode: exampleSources['charts/venn/venn.dart']!,
  option: ChartOption(
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(
            dim: Dim.x,
            fieldName: "category",
            accessor: (datum, _) => datum["category"],
          ),
          Encoder.of(
            dim: Dim.y,
            fieldName: "value",
            accessor: (datum, _) => datum["value"],
          ),
          Encoder.of(
            dim: Dim.style,
            fieldName: "key",
            accessor: (datum, _) => datum["key"],
          ),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/antv/lastfm.json',
        ),
        transforms: [],
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
  ),
);
