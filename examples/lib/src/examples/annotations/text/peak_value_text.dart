import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final peakValueTextExample = _peakValueText();

ExampleItem _peakValueText() {
  final data = ConstDataProvider(_temperatureData);
  List<Encoder<Map<String, Object?>>> positionEncoders() => [
    Encoder.of(dim: Dim.x, accessor: (e, _) => e['month']),
    Encoder.of(dim: Dim.y, accessor: (e, _) => e['temperature']),
    Encoder.of(dim: Dim.style, accessor: (e, _) => e['city']),
  ];

  return ExampleItem(
    '文本标记折线图',
    'assets/previews/annotations/text/peak_value_text.png',
    sourceCode: exampleSources['annotations/text/peak_value_text.dart']!,
    option: ChartOption(
      marks: [
        LineMark<Map<String, Object?>>(
          encoders: positionEncoders(),
          dataProvider: data,
          lineStyle: MonotoneXCurve(smooth: 0.4),
        ),
        TextMark<Map<String, Object?>>(
          encoders: [
            ...positionEncoders(),
            Encoder.of(dim: Dim.label, accessor: (e, _) => '峰值：${e['temperature']}'),
          ],
          dataProvider: data,
          transforms: [
            SelectYTransform(selector: MarkSelectors.max, groupBy: [Dim.style]),
          ],
          align: (_, _) => Alignment.bottomCenter,
          offset: (_, _) => const Offset(0, -10),
          style: (_, _) =>
              const LabelStyle(textStyle: TextStyle(color: Colors.orange, fontSize: 16)),
        ),
        PointMark<Map<String, Object?>>(
          encoders: [
            ...positionEncoders(),
            Encoder.valueOf(dim: Dim.width, value: 8),
            Encoder.valueOf(dim: Dim.height, value: 8),
          ],
          dataProvider: data,
          transforms: [
            SelectYTransform(selector: MarkSelectors.max, groupBy: [Dim.style]),
          ],
        ),
      ],
      interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
    ),
  );
}

const List<Map<String, Object?>> _temperatureData = [
  {'month': 'Jan', 'city': 'Tokyo', 'temperature': 7.0},
  {'month': 'Jan', 'city': 'London', 'temperature': 3.9},
  {'month': 'Feb', 'city': 'Tokyo', 'temperature': 6.9},
  {'month': 'Feb', 'city': 'London', 'temperature': 4.2},
  {'month': 'Mar', 'city': 'Tokyo', 'temperature': 9.5},
  {'month': 'Mar', 'city': 'London', 'temperature': 5.7},
  {'month': 'Apr', 'city': 'Tokyo', 'temperature': 14.5},
  {'month': 'Apr', 'city': 'London', 'temperature': 8.5},
  {'month': 'May', 'city': 'Tokyo', 'temperature': 18.4},
  {'month': 'May', 'city': 'London', 'temperature': 11.9},
  {'month': 'Jun', 'city': 'Tokyo', 'temperature': 21.5},
  {'month': 'Jun', 'city': 'London', 'temperature': 15.2},
  {'month': 'Jul', 'city': 'Tokyo', 'temperature': 25.2},
  {'month': 'Jul', 'city': 'London', 'temperature': 17.0},
  {'month': 'Aug', 'city': 'Tokyo', 'temperature': 26.5},
  {'month': 'Aug', 'city': 'London', 'temperature': 16.6},
  {'month': 'Sep', 'city': 'Tokyo', 'temperature': 23.3},
  {'month': 'Sep', 'city': 'London', 'temperature': 14.2},
  {'month': 'Oct', 'city': 'Tokyo', 'temperature': 18.3},
  {'month': 'Oct', 'city': 'London', 'temperature': 10.3},
  {'month': 'Nov', 'city': 'Tokyo', 'temperature': 13.9},
  {'month': 'Nov', 'city': 'London', 'temperature': 6.6},
  {'month': 'Dec', 'city': 'Tokyo', 'temperature': 9.6},
  {'month': 'Dec', 'city': 'London', 'temperature': 4.8},
];
