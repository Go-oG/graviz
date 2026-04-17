import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final barVarWidthExample = ExampleItem(
  "可变宽度条形图",
  'assets/previews/charts/bar/bar_var_width.png',
  sourceCode: exampleSources['charts/bar/bar_var_width.dart']!,
  option: ChartOption(
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [
          xField('country'),
          yField('value'),
          styleField('country'),
          Encoder.of(dim: Dim.width, fieldName: 'weight', accessor: (e, _) => (e)['gdp']),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/90873879-09d7-4842-a493-03fb560267bc.csv',
        ),
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  ),
);
