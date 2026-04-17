import 'package:material_ui/material_ui.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final liquidPinExample = ExampleItem(
  "水滴状水波图",
  'assets/previews/charts/liquid/liquid_pin.png',
  sourceCode: exampleSources['charts/liquid/liquid_pin.dart']!,
  option: _liquidPin(),
  builder: (_) => shared.LiquidChart(optionBuilder: _liquidPin),
);

ChartOption _liquidPin() {
  return shared.buildLiquidChart(
    percent: 0.581,
    clipPath: _pinPath(),
    contentText: '${(0.581 * 100).toStringAsFixed(1)}%',
    contentStyle: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700),
  );
}

Path _pinPath() {
  return Path()
    ..moveTo(110, 220)
    ..cubicTo(88, 188, 36, 136, 36, 84)
    ..cubicTo(36, 38, 70, 0, 110, 0)
    ..cubicTo(150, 0, 184, 38, 184, 84)
    ..cubicTo(184, 136, 132, 188, 110, 220)
    ..close();
}
