import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final sunburstWithColorExample = ExampleItem(
  '旭日图自定义颜色',
  'assets/previews/relationships/sunburst/sunburst_with_color.png',
  sourceCode: exampleSources['relationships/sunburst/sunburst_with_color.dart']!,
  option: shared.sunburstChart(style: _style),
);

const _colors = [
  (Color(0xFF4295FF), 1),
  (Color(0xFF4DD1D1), 1),
  (Color(0xFFF29A68), 1),
  (Color(0xFFE1A3FF), 2),
  (Color(0xFF9D90FF), 2),
  (Color(0xFF89D66D), 2),
  (Color(0xFFD0AE66), 2),
  (Color(0xFFF9A3DA), 2),
  (Color(0xFF58B0C8), 2),
  (Color(0xFF5FD897), 2),
  (Color(0xFFC2CE5C), 2),
  (Color(0xFFCFA1FE), 2),
  (Color(0xFF56A1D0), 2),
  (Color(0xFF63EC9F), 2),
  (Color(0xFFDBA36D), 2),
  (Color(0xFFFA9FF8), 2),
  (Color(0xFF959CE4), 3),
  (Color(0xFFCDEF7C), 3),
  (Color(0xFFE7DD79), 3),
  (Color(0xFFFBC5ED), 3),
];

PaintStyle _style(shared.SunburstNode node, int index) {
  final (color, depth) = _colors[index % _colors.length];
  return shared.sunburstFill(shared.fadeWithDepth(color, node.depth, fromDepth: depth));
}
