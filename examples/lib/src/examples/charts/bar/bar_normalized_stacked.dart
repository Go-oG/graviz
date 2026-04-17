import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final barNormalizedStackedExample = ExampleItem(
  "归一化堆叠条形图",
  'assets/previews/charts/bar/bar_normalized_stacked.png',
  sourceCode: exampleSources['charts/bar/bar_normalized_stacked.dart']!,
  option: ChartOption(
    coord: [
      Cartesian(axisStyles: [AxisSpec.ofY(label: AxisLabel(interval: 0))], transposed: true),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [
          xField("state"),
          yField("population", scale: ScaleSpec(nice: false)),
          styleField("age"),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/f129b517-158d-41a9-83a3-3294d639b39e.csv',
        ),
        transforms: [
          StackMarkTransform(),
          SortXMarkTransform(reverse: false, by: Dim.y),
          NormalizeMarkTransform(),
        ],
      ),
    ],
  ),
);
