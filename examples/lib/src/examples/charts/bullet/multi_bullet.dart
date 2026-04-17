import 'package:material_ui/material_ui.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final multiBulletExample = ExampleItem(
  '多条子弹图',
  'assets/previews/charts/bullet/multi_bullet.png',
  sourceCode: exampleSources['charts/bullet/multi_bullet.dart']!,
  option: _multiBullet(),
);

ChartOption _multiBullet() {
  final data = [
    {'title': '5🌟', 'ranges': 100, 'measures': 40, 'target': 85},
    {'title': '4🌟', 'ranges': 100, 'measures': 80, 'target': 40},
    {'title': '3🌟', 'ranges': 100, 'measures': 20, 'target': 22},
    {'title': '0-2🌟', 'ranges': 100, 'measures': 30, 'target': 10},
  ];

  return shared.bulletChart(
    ranges: data,
    measures: data,
    targets: data,
    rangeStyle: (e, i) => const PaintStyle.fill(fillColor: Color(0xfff0efff)),
    measureStyle: (e, i) => const PaintStyle.fill(fillColor: Color(0xff5b8ff9)),
    targetStyle: (e, i) => const PaintStyle.fill(fillColor: Colors.red),
    targetWidth: 1.6,
  );
}
