import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final sunburstCustomStyleExample = ExampleItem(
  '旭日图自定义样式',
  'assets/previews/relationships/sunburst/sunburst_custom_style.png',
  sourceCode: exampleSources['relationships/sunburst/sunburst_custom_style.dart']!,
  option: shared.sunburstChart(style: _style),
);

PaintStyle _style(shared.SunburstNode node, int _) => shared.sunburstFill(switch (node.data['label']) {
  '类别 3' => const Color(0xFFF52737),
  '类别 2.1.1' => const Color(0xFFF66370),
  _ => shared.branchColor(node),
});
