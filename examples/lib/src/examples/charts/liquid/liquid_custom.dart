import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final liquidCustomExample = ExampleItem(
  "自定义形状水波图",
  'assets/previews/charts/liquid/liquid_custom.png',
  sourceCode: exampleSources['charts/liquid/liquid_custom.dart']!,
  option: _liquidCustom(),
  builder: (_) => shared.LiquidChart(optionBuilder: _liquidCustom),
);

ChartOption _liquidCustom() {
  return shared.buildLiquidChart(percent: 0.3, clipPath: _starPath());
}

Path _starPath() {
  const center = Offset(110, 110);
  const outerRadius = 110.0;
  const innerRadius = 55.0;
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final radius = i.isEven ? outerRadius : innerRadius;
    final angle = -math.pi / 2 + i * math.pi / 5;
    final point = center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
    if (i == 0) {
      path.moveTo(point.dx, point.dy);
    } else {
      path.lineTo(point.dx, point.dy);
    }
  }
  return path..close();
}
