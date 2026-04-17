import '../../../data/common.dart';
import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final barBasicGroupedExample = ExampleItem(
  "简单分组柱形图",
  'assets/previews/charts/bar/bar_basic_grouped.png',
  sourceCode: exampleSources['charts/bar/bar_basic_grouped.dart']!,
  option: ChartOption(
    marks: [
      IntervalMark<Map<String, Object>>(
        encoders: [
          ...xyFields('月份', '月均降雨量', xScale: ScaleSpec(outerPadding: 0.05)),
          styleField('name'),
        ],
        dataProvider: ConstDataProvider(CommonDatas.data3),
        transforms: [DodgeTransform()],
      ),
    ],
  ),
);
