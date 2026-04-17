import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final intervalPointExample = _intervalPoint();

ExampleItem _intervalPoint() {
  final data = ConstDataProvider(_durationData);

  return ExampleItem(
    '点标记的条形图',
    'assets/previews/annotations/shape/interval_point.png',
    sourceCode: exampleSources['annotations/shape/interval_point.dart']!,
    option: ChartOption(
      padding: const EdgeInsets.only(right: 30),
      marks: [
        IntervalMark<Map<String, Object?>>(
          encoders: [
            Encoder.of(dim: Dim.x, accessor: (e, _) => e['value']),
            Encoder.of(dim: Dim.y, accessor: (e, _) => e['month']),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle(fillColor: Color(0xa65b8ff9), strokeColor: Color(0xff5b8ff9)),
            ),
          ],
          dataProvider: data,
        ),
        PointMark<Map<String, Object?>>(
          encoders: [
            Encoder.of(dim: Dim.x, accessor: (e, _) => e['tick']),
            Encoder.of(dim: Dim.y, accessor: (e, _) => e['month']),
            Encoder.valueOf(dim: Dim.shape, value: ShapeSpec.rect),
            Encoder.valueOf(dim: Dim.width, value: 3),
            Encoder.valueOf(dim: Dim.height, value: 15),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle.fill(fillColor: Colors.red),
            ),
          ],
          dataProvider: data,
        ),
      ],
      interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
    ),
  );
}

const List<Map<String, Object?>> _durationData = [
  {'month': 'Jan', 'tick': 9.3, 'value': 11.5},
  {'month': 'Feb', 'tick': 10.5, 'value': 12.0},
  {'month': 'Mar', 'tick': 11.2, 'value': 11.7},
  {'month': 'Apr', 'tick': 11.2, 'value': 12.4},
  {'month': 'May', 'tick': 12.7, 'value': 13.5},
  {'month': 'Jun', 'tick': 13.1, 'value': 11.9},
  {'month': 'Jul', 'tick': 12.2, 'value': 14.6},
  {'month': 'Aug', 'tick': 12.2, 'value': 17.2},
  {'month': 'Sep', 'tick': 10.1, 'value': 16.9},
  {'month': 'Oct', 'tick': 14.5, 'value': 15.4},
  {'month': 'Nov', 'tick': 14.5, 'value': 16.9},
  {'month': 'Dec', 'tick': 15.5, 'value': 17.2},
];
