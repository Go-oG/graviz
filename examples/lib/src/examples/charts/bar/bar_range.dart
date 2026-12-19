import '../../../data/common.dart';
import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final barRangeExample = ExampleItem(
  "区间条形图",
  'assets/previews/charts/bar/bar_range.png',
  sourceCode: exampleSources['charts/bar/bar_range.dart']!,
  option: ChartOption(
    marks: [
      IntervalMark<Map<String, Object>>(
        encoders: [
          xOf((e) => (e)['month'], fieldName: 'month'),
          yOf((e) => [(e)['end'], (e)['start']], fieldName: ''),
          styleOf((e) =>
                (e)['month'] == 'Total' ? 'Total' : ((e['profit'] as num) > 0 ? 'Increase' : 'Decrease'), fieldName: ''),
        ],
        dataProvider: ConstDataProvider(CommonDatas.data4),
      ),
    ],
  ),
);
