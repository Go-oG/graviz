import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final barFixedCorneredExample = ExampleItem(
  "固定宽度圆角条形图",
  'assets/previews/charts/bar/bar_fixed_cornered.png',
  sourceCode: exampleSources['charts/bar/bar_fixed_cornered.dart']!,
  option: ChartOption(
    marks: [
      IntervalMark<Map<String, Object>>(
        corner: Corner.only(topLeft: 10, topRight: 20, bottomRight: 30, bottomLeft: 40),
        encoders: [
          xField("name"),
          yField("value"),
          styleField('name'),
       //   Encoder.valueOf(dim: Dim.shape, value: ShapeType.rrect),
          Encoder.valueOf(dim: Dim.width, value: 80),
        ],
        dataProvider: ConstDataProvider([
          {"name": "MODIFY", "value": 138, "washaway": 0.21014492753623193},
          {"name": "PRERELEASE", "value": 109, "washaway": 0.5596330275229358},
          {"name": "RELEASING", "value": 48, "washaway": 0},
        ]),
      ),
    ],
  )
);
