import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final barLayeredExample = ExampleItem(
  "层叠条形图",
  'assets/previews/analysis/group/bar_layered.jpg',
  sourceCode: exampleSources['analysis/group/bar_layered.dart']!,
  option: _barLayered(),
);

ChartOption _barLayered() {
  return ChartOption(
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (e, _) => e['age'].toString()),
          Encoder.of(dim: Dim.y, accessor: (e, _) => e['people']),
          Encoder.of(
            dim: Dim.style,
            accessor: (e, _) => e['sex'],
            scale: const ScaleSpec(
              type: ScaleType.ordinal,
              ranges: [Color(0xffca8861), Color(0xff675193)],
            ),
          ),
          Encoder.valueOf(dim: Dim.opacity, value: 0.7),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/87b2ff47-2a33-4509-869c-dae4cdd81163.csv',
          transform: [FilterTransform((row) => row['year'] == 2000)],
        ),
        transforms: [
          GroupNTransform(
            groupBy: [Dim.x, Dim.style],
            reducers: [ReducerItem.of(dim: Dim.y, reducer: Reducers.sum)],
          ),
        ],
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  );
}
