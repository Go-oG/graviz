import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final torusKnotExample = ExampleItem(
  'Torus Knot 环面结',
  'assets/previews/creative/math/torus_knot.png',
  sourceCode: exampleSources['creative/math/torus_knot.dart']!,
  option: _torusKnot(),
);

ChartOption _torusKnot() {
  const radius = 1.0;
  const tube = 0.35;
  const p = 3.0;
  const q = 7.0;
  final points = sampleParametric(2200, 0, mathTau, (t) {
    final x = (radius + tube * math.cos(q * t)) * math.cos(p * t);
    final y = (radius + tube * math.cos(q * t)) * math.sin(p * t);
    final z = tube * math.sin(q * t);
    return Offset(x, y + z * 0.35);
  });
  return buildPathOption(
    points,
    colors: const [Color(0xff111827), Color(0xff2563eb), Color(0xff22c55e)],
    strokeWidth: 1.9,
    padding: 26,
    close: true,
  );
}
