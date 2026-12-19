import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final barAggregatedExample = ExampleItem(
  "聚合条形图",
  'assets/previews/analysis/group/bar_aggregated.png',
  sourceCode: exampleSources['analysis/group/bar_aggregated.dart']!,
  option: _barAggregated(),
);

ChartOption _barAggregated() {
  return ChartOption(
    marks: [
      IntervalMark<Map<String, Object?>>(
        transforms: [
          GroupXTransform.max(Dim.y),
        ],
        encoders: [
          xOf((e) => e['clarity'], fieldName: 'clarity'),
          yOf((e) => e['price'], fieldName: 'price'),
          styleOf((e) => e['clarity'], fieldName: 'clarity'),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/antv/diamond.json',
        ),
      ),
    ],
    interactions: Interactions.basic(shared: false),
  );
}
