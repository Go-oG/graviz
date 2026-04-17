import 'dart:ui';

import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final pointStyleExample = ExampleItem(
  "point 样式",
  'assets/previews/charts/point/point_style.png',
  sourceCode: exampleSources['charts/point/point_style.dart']!,
  option: _buildPointStyle(),
);

ChartOption _buildPointStyle() {
  return ChartOption(
    marks: [
      PointMark<Map<String, Object>>(
        encoders: [
          xField('x'),
          yField('y'),
          Encoder.of(dim: Dim.width, accessor: (e, _) => (e)['size']),
          Encoder.of(dim: Dim.shape, accessor: (e, _) => (e)['shape']),
          Encoder.of(
            dim: Dim.style,
            fieldName: 'hot',
            accessor: (e, _) {
              final hot = (e)['hot'] as bool;
              return PaintStyle(
                strokeColor: hot ? const Color(0xfff5222d) : const Color(0xff0958d9),
                strokeWidth: 2,
                fillColor: hot ? const Color(0x33f5222d) : const Color(0x331677ff),
              );
            },
          ),
        ],
        dataProvider: ConstDataProvider([
          {'x': 12, 'y': 28, 'size': 12, 'shape': ShapeSpec.circle, 'hot': false},
          {'x': 28, 'y': 72, 'size': 18, 'shape': ShapeSpec.rect, 'hot': true},
          {'x': 46, 'y': 40, 'size': 15, 'shape': ShapeSpec.triangle, 'hot': false},
          {'x': 68, 'y': 86, 'size': 24, 'shape': ShapeSpec.circle, 'hot': true},
          {'x': 82, 'y': 52, 'size': 20, 'shape': ShapeSpec.rect, 'hot': false},
        ]),
      ),
    ],
  );
}
