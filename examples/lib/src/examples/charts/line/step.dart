import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final stepExample = ExampleItem(
  "阶梯折线图",
  'assets/previews/charts/line/step.png',
  sourceCode: exampleSources['charts/line/step.dart']!,
  option: ChartOption(
    padding: linePadding,
    theme: lineTheme,
    coord: [lineAxes('month', 'value')],
    marks: [
      LineMark<Map<String, Object?>>(
        lineStyle: StepLineStyle.after(),
        encoders: [
          xField('month'),
          yField('value', scale: const ScaleSpec(domains: [20, 120], interval: 20)),
        ],
        dataProvider: ConstDataProvider([
          {"month": "Jan", "value": 51},
          {"month": "Feb", "value": 91},
          {"month": "Mar", "value": 34},
          {"month": "Apr", "value": 47},
          {"month": "May", "value": 63},
          {"month": "June", "value": 58},
          {"month": "July", "value": 56},
          {"month": "Aug", "value": 77},
          {"month": "Sep", "value": 99},
          {"month": "Oct", "value": 106},
          {"month": "Nov", "value": 88},
          {"month": "Dec", "value": 56},
        ]),
      ),
    ],
  ),
);
