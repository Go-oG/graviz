import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

ChartOption buildLogBar() {
  return ChartOption(
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [yField('letter'), xField('frequency')],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/fb9db6b7-23a5-4c23-bbef-c54a55fee580.csv',
        ),
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  );
}

final barLogExample = ExampleItem(
  '水平对数条形图',
  'assets/previews/charts/bar/bar_log.png',
  sourceCode: exampleSources['charts/bar/bar_log.dart']!,
  option: buildLogBar(),
);
