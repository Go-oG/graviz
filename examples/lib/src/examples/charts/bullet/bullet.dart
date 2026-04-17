import 'package:material_ui/material_ui.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final bulletExample = ExampleItem(
  '子弹图',
  'assets/previews/charts/bullet/bullet.png',
  sourceCode: exampleSources['charts/bullet/bullet.dart']!,
  option: _bullet(),
);

ChartOption _bullet() {
  final data = [
    {'title': '满意度', 'ranges': 100, 'measures': 80, 'target': 85},
  ];

  return shared.bulletChart(
    ranges: data,
    measures: data,
    targets: data,
    rangeStyle: (e, i) => const PaintStyle.fill(fillColor: Color(0xfff0efff)),
    measureStyle: (e, i) => const PaintStyle.fill(fillColor: Color(0xff5b8ff9)),
    targetStyle: (e, i) => const PaintStyle.fill(fillColor: Color(0xff3d76dd)),
  );
}
