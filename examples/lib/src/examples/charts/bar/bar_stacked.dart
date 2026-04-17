import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final barStackedExample = ExampleItem(
  "堆叠条形图",
  'assets/previews/charts/bar/bar_stacked.png',
  sourceCode: exampleSources['charts/bar/bar_stacked.dart']!,
  option: ChartOption(
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(dim: Dim.x, fieldName: 'state', accessor: (e, _) => (e)['state']),
          Encoder.of(dim: Dim.y, fieldName: 'population', accessor: (e, _) => (e)['population']),
          Encoder.of(dim: Dim.style, fieldName: 'age', accessor: (e, _) => e['age']),
        ],
        transforms: [StackMarkTransform(), SortXMarkTransform(reverse: true)],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/f129b517-158d-41a9-83a3-3294d639b39e.csv',
        ),
      ),
    ],
    coord: [
      Cartesian(
        axisStyles: [AxisSpec.ofX(label: AxisLabel(rotate: Angle.degrees(90), padding: 4))],
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  ),
);
