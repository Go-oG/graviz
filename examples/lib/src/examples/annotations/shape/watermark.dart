import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final watermarkExample = _watermark();

ExampleItem _watermark() {
  final data = ConstDataProvider(_profitData);

  return ExampleItem(
    '徽章水印',
    'assets/previews/annotations/shape/watermark.png',
    sourceCode: exampleSources['annotations/shape/watermark.dart']!,
    option: ChartOption(
      marks: [
        IntervalMark<Map<String, Object?>>(
          encoders: [
            Encoder.of(dim: Dim.x, accessor: (e, _) => e['month']),
            Encoder.of(dim: Dim.y, accessor: (e, _) => [e['start'], e['end']]),
            Encoder.of(dim: Dim.style, accessor: (e, _) => _profitStyle(e)),
          ],
          dataProvider: data,
        ),
        // ShapeMark<Object?>.staticShapes(
        //   shapes: (view) {
        //     final center = Offset(view.width * 0.8, view.height * 0.7);
        //     return [
        //       CircleShape(center: center, radius: 65),
        //       CircleShape(center: center, radius: 50),
        //       TextShape(
        //         text: '数据保密',
        //         alignPoint: center,
        //         align: Alignment.center,
        //         labelStyle: const LabelStyle(
        //           rotate: Angle.degrees(30),
        //           textStyle: TextStyle(
        //             color: Color(0x4dff0000),
        //             fontSize: 20,
        //           ),
        //         ),
        //       ),
        //     ];
        //   },
        //   style: (shape) => shape is TextShape
        //       ? PaintStyle.empty
        //       : const PaintStyle.stroke(
        //           strokeColor: Color(0x4dff0000),
        //           strokeWidth: 3,
        //         ),
        // ),
      ],
      interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
    ),
  );
}

PaintStyle _profitStyle(Map<String, Object?> row) {
  final color = switch (row['month']) {
    'Total' => const Color(0xff96a6a6),
    _ when (row['profit'] as num? ?? 0) > 0 => const Color(0xff64b5f6),
    _ => const Color(0xffef6c00),
  };
  return PaintStyle(fillColor: color, strokeColor: const Color(0xff697474));
}

const List<Map<String, Object?>> _profitData = [
  {'month': 'Jan.', 'profit': 387264, 'start': 0, 'end': 387264},
  {'month': 'Feb.', 'profit': 772096, 'start': 387264, 'end': 1159360},
  {'month': 'Mar.', 'profit': 638075, 'start': 1159360, 'end': 1797435},
  {'month': 'Apr.', 'profit': -211386, 'start': 1797435, 'end': 1586049},
  {'month': 'May', 'profit': -138135, 'start': 1586049, 'end': 1447914},
  {'month': 'Jun', 'profit': -267238, 'start': 1447914, 'end': 1180676},
  {'month': 'Jul.', 'profit': 431406, 'start': 1180676, 'end': 1612082},
  {'month': 'Aug.', 'profit': 363018, 'start': 1612082, 'end': 1975100},
  {'month': 'Sep.', 'profit': -224638, 'start': 1975100, 'end': 1750462},
  {'month': 'Oct.', 'profit': -299867, 'start': 1750462, 'end': 1450595},
  {'month': 'Nov.', 'profit': 607365, 'start': 1450595, 'end': 2057960},
  {'month': 'Dec.', 'profit': 1106986, 'start': 2057960, 'end': 3164946},
  {'month': 'Total', 'start': 0, 'end': 3164946},
];
