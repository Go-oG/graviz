import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final lineZeroValuesExample = ExampleItem(
  '零值折线图',
  'assets/previews/charts/line/line_zero_values.png',
  sourceCode: exampleSources['charts/line/line_zero_values.dart']!,
  option: ChartOption(
    padding: linePadding,
    theme: lineTheme,
    coord: [lineAxes('date', 'count')],
    marks: [
      LineMark<Map<String, Object?>>(
        clip: false,
        encoders: [
          xField('date'),
          yField('count', scale: const ScaleSpec(domains: [0, 1], interval: 0.2)),
        ],
        dataProvider: ConstDataProvider([
          for (var day = 10; day <= 16; day++) {'date': '06–$day', 'count': 0},
        ]),
      ),
    ],
  ),
);
