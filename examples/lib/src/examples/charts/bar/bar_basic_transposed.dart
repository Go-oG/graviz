import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final barBasicTransposedExample = ExampleItem(
  "简单条形图",
  'assets/previews/charts/bar/bar_basic_transposed.png',
  sourceCode: exampleSources['charts/bar/bar_basic_transposed.dart']!,
  option: ChartOption(
    coord: [Cartesian(transposed: true)],
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [xField('year'), yField('sales')],
        dataProvider: ConstDataProvider([
          {"year": "1951 年", "sales": 38},
          {"year": "1952 年", "sales": 52},
          {"year": "1956 年", "sales": 61},
          {"year": "1957 年", "sales": 145},
          {"year": "1958 年", "sales": 48},
          {"year": "1959 年", "sales": 38},
          {"year": "1960 年", "sales": 38},
          {"year": "1962 年", "sales": 38},
        ]),
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
  ),
);
