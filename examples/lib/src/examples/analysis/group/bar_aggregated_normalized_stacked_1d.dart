import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final barAggregatedNormalizedStacked1dExample = ExampleItem(
  "一维聚合堆叠条形图",
  'assets/previews/analysis/group/bar_aggregated_normalized_stacked_1d.png',
  sourceCode: exampleSources['analysis/group/bar_aggregated_normalized_stacked_1d.dart']!,
  option: _barAggregatedNormalizedStacked1d(),
);

ChartOption _barAggregatedNormalizedStacked1d() {
  return ChartOption(
    coord: [Cartesian(transposed: true)],
    marks: [
      IntervalMark<Map<String, Object?>>(
        label: DataLabel(position: (e) => LabelPosition.center),
        encoders: [
          Encoder.valueOf(dim: Dim.x, value: 'all'),
          Encoder.of(dim: Dim.y, accessor: (e, _) => 1),
          Encoder.of(dim: Dim.style, accessor: (e, _) => e['sex'].toString()),
        ],
        dataProvider: AssetDataProvider(asset: 'assets/data/antv/penguins.json'),
        transforms: [
          GroupTransform(
            groupBy: [Dim.style],
            reducers: [ReducerItem.of(dim: Dim.x, reducer: Reducers.count)],
          ),
          StackMarkTransform(),
          NormalizeMarkTransform(),
        ],
      ),
    ],
  );
}
