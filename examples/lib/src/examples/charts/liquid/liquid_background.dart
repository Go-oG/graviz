import 'package:material_ui/material_ui.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final liquidBackgroundExample = ExampleItem(
  "带背景水波图",
  'assets/previews/charts/liquid/liquid_background.png',
  sourceCode: exampleSources['charts/liquid/liquid_background.dart']!,
  option: _liquidBackground(),
  builder: (_) => shared.LiquidChart(optionBuilder: _liquidBackground),
);

ChartOption _liquidBackground() {
  return shared.buildLiquidChart(percent: 0.3, backgroundColor: Colors.pink);
}
