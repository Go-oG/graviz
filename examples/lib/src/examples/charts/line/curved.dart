import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final curvedExample = _build();

ExampleItem _build() {
  final dp = ConstDataProvider([
    {"month": "Jan", "city": "Tokyo", "temperature": 7},
    {"month": "Jan", "city": "London", "temperature": 3.9},
    {"month": "Feb", "city": "Tokyo", "temperature": 6.9},
    {"month": "Feb", "city": "London", "temperature": 4.2},
    {"month": "Mar", "city": "Tokyo", "temperature": 9.5},
    {"month": "Mar", "city": "London", "temperature": 5.7},
    {"month": "Apr", "city": "Tokyo", "temperature": 14.5},
    {"month": "Apr", "city": "London", "temperature": 8.5},
    {"month": "May", "city": "Tokyo", "temperature": 18.4},
    {"month": "May", "city": "London", "temperature": 11.9},
    {"month": "Jun", "city": "Tokyo", "temperature": 21.5},
    {"month": "Jun", "city": "London", "temperature": 15.2},
    {"month": "Jul", "city": "Tokyo", "temperature": 25.2},
    {"month": "Jul", "city": "London", "temperature": 17},
    {"month": "Aug", "city": "Tokyo", "temperature": 26.5},
    {"month": "Aug", "city": "London", "temperature": 16.6},
    {"month": "Sep", "city": "Tokyo", "temperature": 23.3},
    {"month": "Sep", "city": "London", "temperature": 14.2},
    {"month": "Oct", "city": "Tokyo", "temperature": 18.3},
    {"month": "Oct", "city": "London", "temperature": 10.3},
    {"month": "Nov", "city": "Tokyo", "temperature": 13.9},
    {"month": "Nov", "city": "London", "temperature": 6.6},
    {"month": "Dec", "city": "Tokyo", "temperature": 9.6},
    {"month": "Dec", "city": "London", "temperature": 4.8},
  ]);
  final encoders = <Encoder<Map<String, Object?>>>[
    xField('month'),
    yField('temperature', scale: const ScaleSpec(domains: [0, 30], interval: 5)),
    styleField('city'),
  ];

  return ExampleItem(
    "曲线折线图",
    'assets/previews/charts/line/curved.png',
    sourceCode: exampleSources['charts/line/curved.dart']!,
    option: ChartOption(
      padding: linePadding,
      theme: lineTheme,
      legend: lineLegend,
      coord: [lineAxes('month', 'temperature', yFormat: (value) => '${(value as num).round()}°C')],
      marks: [
        LineMark<Map<String, Object?>>(lineStyle: MonotoneXCurve(smooth: 0.5), encoders: encoders, dataProvider: dp),
        PointMark<Map<String, Object?>>(encoders: encoders, dataProvider: dp),
      ],
    ),
  );
}
