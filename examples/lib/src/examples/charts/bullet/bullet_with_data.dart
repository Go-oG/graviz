import 'package:material_ui/material_ui.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final bulletWithDataExample = ExampleItem(
  '子弹图更多数据',
  'assets/previews/charts/bullet/bullet_with_data.png',
  sourceCode: exampleSources['charts/bullet/bullet_with_data.dart']!,
  option: _bulletWithData(),
);

ChartOption _bulletWithData() {
  final data = [
    {'title': '满意度', 'ranges': 100, 'measures': 60, 'target': 90},
    {'title': '满意度', 'ranges': 80, 'measures': 10},
    {'title': '满意度', 'ranges': 30},
  ];
  final ranges = data.where((e) => e['ranges'] != null).toList();
  final measures = data.where((e) => e['measures'] != null).toList();
  final targets = data.where((e) => e['target'] != null).toList();

  return shared.bulletChart(
    ranges: ranges,
    measures: measures,
    targets: targets,
    rangeName: (e, i) => ['优', '良', '差'][i],
    measureName: (e, i) => ['下半年', '上半年'][i],
    targetName: (e, i) => '目标',
    rangeStyle: (e, i) => PaintStyle.fill(fillColor: _multiColors[i]),
    measureStyle: (e, i) => PaintStyle.fill(fillColor: _multiColors[i + 3]),
    targetStyle: (e, i) => const PaintStyle.fill(fillColor: Color(0xff39a3f4)),
    legend: const Legend(position: Position.top, align: Align.center),
    sharedTooltip: true,
  );
}

const _multiColors = [
  Color(0xffbfeec8),
  Color(0xffffe0b0),
  Color(0xffffbcb8),
  Color(0xff61ddaa),
  Color(0xff5b8ff9),
  Color(0xff39a3f4),
];
