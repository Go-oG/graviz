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
          GroupXTransform(
            reducers: [ReducerItem.of(dim: Dim.y, reducer: Reducers.max)],
          ),
        ],
        encoders: [
          Encoder.of(dim: Dim.x, fieldName: 'clarity', accessor: (e, _) => e['clarity']),
          Encoder.of(dim: Dim.y, fieldName: 'price', accessor: (e, _) => e['price']),
          Encoder.of(dim: Dim.style, fieldName: 'clarity', accessor: (e, _) => e['clarity']),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/antv/diamond.json',
        ),
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  );
}
