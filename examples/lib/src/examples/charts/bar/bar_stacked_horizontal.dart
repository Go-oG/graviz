import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final barStackedHorizontalExample = ExampleItem(
  "堆叠水平条形图",
  'assets/previews/charts/bar/bar_stacked_horizontal.png',
  sourceCode: exampleSources['charts/bar/bar_stacked_horizontal.dart']!,
  option: ChartOption(
    coord: [
      Cartesian(axisStyles: [AxisSpec.ofY(label: AxisLabel(interval: 0, hideOverLap: false))], transposed: true),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [yField('population'), xField('state'), styleField('age')],
        transforms: [
          StackMarkTransform(),
          SortByMarkTransform(reverse: true, by: Dim.y, group: [Dim.x]),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/f129b517-158d-41a9-83a3-3294d639b39e.csv',
        ),
      ),
    ],
  ),
);
