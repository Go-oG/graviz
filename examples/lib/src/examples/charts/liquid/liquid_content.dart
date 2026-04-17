import 'package:material_ui/material_ui.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final liquidContentExample = ExampleItem(
  "水波图文本内容",
  'assets/previews/charts/liquid/liquid_content.png',
  sourceCode: exampleSources['charts/liquid/liquid_content.dart']!,
  option: _liquidContent(),
  builder: (_) => shared.LiquidChart(optionBuilder: _liquidContent),
);

ChartOption _liquidContent() {
  return shared.buildLiquidChart(
    percent: 0.581,
    contentText: 'center text',
    contentStyle: const TextStyle(
      color: Colors.black,
      fontSize: 24,
      fontWeight: FontWeight.w600,
      shadows: [Shadow(color: Colors.white, blurRadius: 2)],
    ),
  );
}
