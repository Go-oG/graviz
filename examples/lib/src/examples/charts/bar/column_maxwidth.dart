import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final columnMaxwidthExample = ExampleItem(
  "限制宽度的柱形图",
  'assets/previews/charts/bar/column_maxwidth.png',
  sourceCode: exampleSources['charts/bar/column_maxwidth.dart']!,
  option:ChartOption(
    marks: [
      IntervalMark<Map<String, Object>>(
        encoders: [
          xField<Map<String, Object>>('letter', fieldName: 'letter'),
          yField<Map<String, Object>>('value', fieldName: 'value'),
          Encoder.valueOf(dim: Dim.width, value: 90),
        ],
        dataProvider: ConstDataProvider([
          {'letter': 'A', 'value': 120},
        ]),
      ),
    ],
  )
);
