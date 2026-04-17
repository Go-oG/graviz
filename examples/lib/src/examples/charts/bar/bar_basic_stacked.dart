import '../../../data/common.dart';
import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final barBasicStackedExample = ExampleItem(
  "简单堆叠柱形图",
  'assets/previews/charts/bar/bar_basic_stacked.png',
  sourceCode: exampleSources['charts/bar/bar_basic_stacked.dart']!,
  option: ChartOption(
    marks: [
      IntervalMark<Map<String, Object>>(
        encoders: [xField('月份'), yField('月均降雨量'), styleField('name')],
        dataProvider: ConstDataProvider(CommonDatas.data3),
        transforms: [StackMarkTransform()],
      ),
    ],
  ),
);
