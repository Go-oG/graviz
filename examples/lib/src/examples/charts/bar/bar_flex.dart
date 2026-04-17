import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final barFlexExample = ExampleItem(
  "弹性条形图",
  'assets/previews/charts/bar/bar_flex.png',
  sourceCode: exampleSources['charts/bar/bar_flex.dart']!,
  option: ChartOption(
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [xField('country'), yField('value'), styleField('country')],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/90873879-09d7-4842-a493-03fb560267bc.csv',
        ),
        transforms: [FlexTransform(by: Dim.of("gdp"))],
      ),
    ],
  ),
);
