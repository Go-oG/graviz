import 'package:material_ui/material_ui.dart' hide Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final pointLineExample = _pointLine();

ExampleItem _pointLine() {
  final data = ConstDataProvider(_nutritionData);
  return ExampleItem(
    '线标记的散点图',
    'assets/previews/annotations/line/point_line.png',
    sourceCode: exampleSources['annotations/line/point_line.dart']!,
    option: ChartOption(
      legend: const Legend(show: false),
      marks: [
        PointMark<Map<String, Object?>>(
          id: 'nutrition',
          expectedStyleType: StyleType.both,
          encoders: [
            xField('x', scale: const ScaleSpec(start0: false)),
            yField('y', scale: const ScaleSpec(domains: [0, 165], nice: false)),
            Encoder.of(
              dim: Dim.width,
              accessor: (e, _) => e['z'],
              scale: const ScaleSpec(type: ScaleType.power, base: 0.5, ranges: [20, 80]),
            ),
            Encoder.of(
              dim: Dim.height,
              accessor: (e, _) => e['z'],
              scale: const ScaleSpec(type: ScaleType.power, base: 0.5, ranges: [20, 80]),
            ),
            Encoder.valueOf(dim: Dim.shape, value: ShapeSpec.circle),
            Encoder.of(dim: Dim.label, accessor: (e, _) => e['name']),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle(fillColor: Color(0x4d1890ff), strokeColor: Color(0xff1890ff)),
            ),
          ],
          label: DataLabel(
            position: (_) => LabelPosition.inside,
            text: (element) {
              final text = (element as LeafElement).datum.rowDimData(Dim.label) as String;
              return LabelData([
                LabelItem(
                  text,
                  style: LabelStyle(
                    textStyle: TextStyle(
                      fontFamily: 'NotoSansSC',
                      fontSize: 10,
                      foreground: Paint()
                        ..color = Colors.white
                        ..style = PaintingStyle.stroke
                        ..strokeWidth = 2,
                    ),
                  ),
                ),
                LabelItem(
                  text,
                  style: const LabelStyle(
                    textStyle: TextStyle(
                      fontFamily: 'NotoSansSC',
                      color: Color(0xff1890ff),
                      fontSize: 10,
                    ),
                  ),
                ),
              ]);
            },
          ),
          dataProvider: data,
        ),
        shared.fixedLineY(50),
        shared.fixedLineX(65),
        shared.lineText('Safe sugar intake 50g/day', 50, vertical: false),
        shared.lineText('Safe fat intake 65g/day', 65, vertical: true),
      ],
    ),
  );
}

const List<Map<String, Object?>> _nutritionData = [
  {'x': 95.0, 'y': 95.0, 'z': 13.8, 'name': 'BE'},
  {'x': 86.5, 'y': 102.9, 'z': 14.7, 'name': 'DE'},
  {'x': 80.8, 'y': 91.5, 'z': 15.8, 'name': 'FI'},
  {'x': 80.4, 'y': 102.5, 'z': 12.0, 'name': 'NL'},
  {'x': 80.3, 'y': 86.1, 'z': 11.8, 'name': 'SE'},
  {'x': 78.4, 'y': 70.1, 'z': 16.6, 'name': 'ES'},
  {'x': 74.2, 'y': 68.5, 'z': 14.5, 'name': 'FR'},
  {'x': 73.5, 'y': 83.1, 'z': 10.0, 'name': 'NO'},
  {'x': 71.0, 'y': 93.2, 'z': 24.7, 'name': 'UK'},
  {'x': 69.2, 'y': 57.6, 'z': 10.4, 'name': 'IT'},
  {'x': 68.6, 'y': 20.0, 'z': 16.0, 'name': 'RU'},
  {'x': 65.5, 'y': 126.4, 'z': 35.3, 'name': 'US'},
  {'x': 65.4, 'y': 50.8, 'z': 28.5, 'name': 'HU'},
  {'x': 63.4, 'y': 51.8, 'z': 15.4, 'name': 'PT'},
  {'x': 64.0, 'y': 82.9, 'z': 31.3, 'name': 'NZ'},
];
