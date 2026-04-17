import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final pointAggregatedExample = ExampleItem(
  "聚合气泡图",
  'assets/previews/charts/point/point_aggregated.png',
  sourceCode: exampleSources['charts/point/point_aggregated.dart']!,
  option: _buildAggregatedBubble(),
);

ChartOption _buildAggregatedBubble() {
  return ChartOption(
    marks: [
      PointMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (e, _) => DateTime.parse((e)['time'] as String).hour.toString()),
          Encoder.of(
            dim: Dim.y,
            accessor: (e, _) => DateTime.parse((e)['time'] as String).day.toString(),
            scale: ScaleSpec(type: ScaleType.point, sortDomain: true, reverseDomain: true),
          ),
          styleField('count'),
          Encoder.of(dim: Dim.width, accessor: (e, _) => e['count']),
          Encoder.of(dim: Dim.height, accessor: (e, _) => e['count']),
        ],
        dataProvider: AssetDataProvider(asset: 'assets/data/antv/commits.json'),
        transforms: [
          GroupTransform(
            groupBy: [Dim.y],
            reducers: [
              ReducerItem.of(dim: Dim.width, reducer: Reducers.sum),
              ReducerItem.of(dim: Dim.height, reducer: Reducers.sum),
            ],
          ),
          SortYMarkTransform(),
        ],
      ),
    ],
  );
}
