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
          Encoder.of(dim: Dim.x, fieldName: 'month', accessor: (e, _) => (e)['month']),
          Encoder.of(dim: Dim.y, fieldName: '', accessor: (e, _) => [(e)['end'], (e)['start']]),
          Encoder.of(
            dim: Dim.style,
            fieldName: '',
            accessor: (e, _) =>
                (e)['month'] == 'Total' ? 'Total' : ((e['profit'] as num) > 0 ? 'Increase' : 'Decrease'),
          ),
        ],
        dataProvider: ConstDataProvider(CommonDatas.data4),
      ),
    ],
  ),
);
