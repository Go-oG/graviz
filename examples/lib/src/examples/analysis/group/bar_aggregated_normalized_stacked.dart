import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final barAggregatedNormalizedStackedExample = ExampleItem(
  "聚合归一化堆叠条形图",
  'assets/previews/analysis/group/bar_aggregated_normalized_stacked.jpg',
  sourceCode: exampleSources['analysis/group/bar_aggregated_normalized_stacked.dart']!,
  option: _barAggregatedNormalizedStacked(),
);

ChartOption _barAggregatedNormalizedStacked() {
  return ChartOption(
    coord: [Cartesian(transposed: true)],
    marks: [
      IntervalMark<Map<String, Object?>>(
        label: DataLabel(position: (e) => LabelPosition.center),
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (e, _) => e['age']?.toString()),
          Encoder.of(dim: Dim.y, accessor: (e, _) => e['people']),
          Encoder.of(
            dim: Dim.style,
            accessor: (e, _) => e['sex'],
            scale: const ScaleSpec(
              type: ScaleType.ordinal,
              ranges: [Color(0xffca8861), Color(0xff675193)],
            ),
          ),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/87b2ff47-2a33-4509-869c-dae4cdd81163.csv',
          transform: [FilterTransform((row) => row['year'] == 2000)],
        ),
        transforms: [
          GroupXTransform(
            reducers: [ReducerItem.of(dim: Dim.x, reducer: Reducers.sum)],
          ),
          StackMarkTransform(),
          NormalizeMarkTransform(),
        ],
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
  );
}
