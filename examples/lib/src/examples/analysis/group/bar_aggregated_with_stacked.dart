import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final barAggregatedWithStackedExample = ExampleItem(
  "聚合堆叠条形图",
  'assets/previews/analysis/group/bar_aggregated_with_stacked.jpg',
  sourceCode: exampleSources['analysis/group/bar_aggregated_with_stacked.dart']!,
  option: _barAggregatedWithStacked(),
);

ChartOption _barAggregatedWithStacked() {
  return ChartOption(
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(
            dim: Dim.x,
            accessor: (e, _) => ((e['date'] as DateTime).month - 1).toString(),
          ),
          Encoder.of(dim: Dim.y, accessor: (e, _) => 1),
          Encoder.of(
            dim: Dim.style,
            accessor: (e, _) => e['weather'],
            scale: ScaleSpec(
              domains: ["sun", "fog", "drizzle", "rain", "snow"],
              ranges: ["#e7ba52", "#c7c7c7", "#aec7e8", "#1f77b4", "#9467bd"],
            ),
          ),
          Encoder.of(dim: Dim.series, accessor: (e, _) => e['weather']),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/3ed6f372-5362-4861-a33b-a16a9efbc922.csv',
        ),
        transforms: [
          GroupTransform(
            groupBy: [Dim.x, Dim.series],
            reducers: [ReducerItem.of(dim: Dim.y, reducer: Reducers.count)],
          ),
          StackMarkTransform(sorter: OrderTypeSorter(OrderType.series), reversed: true),
        ],
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
  );
}
