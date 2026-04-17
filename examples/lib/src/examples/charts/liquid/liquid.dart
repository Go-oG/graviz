import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final liquidExample = ExampleItem(
  "水波图",
  'assets/previews/charts/liquid/liquid.png',
  sourceCode: exampleSources['charts/liquid/liquid.dart']!,
  option: _liquid(),
  builder: (_) => shared.LiquidChart(optionBuilder: _liquid),
);

ChartOption _liquid() {
  return shared.buildLiquidChart(percent: 0.3, contentText: "30 %");
}
