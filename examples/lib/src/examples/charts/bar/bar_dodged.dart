import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final barDodgedExample = ExampleItem(
  "分组条形图",
  'assets/previews/charts/bar/bar_dodged.png',
  sourceCode: exampleSources['charts/bar/bar_dodged.dart']!,
  option: ChartOption(
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [xField("state"), yField('population'), styleField('age')],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/f129b517-158d-41a9-83a3-3294d639b39e.csv',
        ),
        transforms: [
          SortXMarkTransform(reverse: true, slice: 6, group: [Dim.x]),
          DodgeTransform(),
        ],
      ),
    ],
  ),
);
