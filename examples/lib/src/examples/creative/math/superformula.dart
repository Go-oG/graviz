import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final superformulaExample = ExampleItem(
  'Superformula 超公式',
  'assets/previews/creative/math/superformula.png',
  sourceCode: exampleSources['creative/math/superformula.dart']!,
  option: _superformula(),
);

ChartOption _superformula() {
  const m = 7.0;
  const a = 1.0;
  const b = 1.0;
  const n1 = 0.3;
  const n2 = 1.7;
  const n3 = 1.7;
  final points = sampleParametric(1800, 0, mathTau, (phi) {
    final p1 = math.pow((math.cos(m * phi / 4) / a).abs(), n2);
    final p2 = math.pow((math.sin(m * phi / 4) / b).abs(), n3);
    final r = math.pow(p1 + p2, -1 / n1).toDouble();
    return Offset(r * math.cos(phi), r * math.sin(phi));
  });
  return buildPathOption(
    points,
    colors: const [Color(0xff111827), Color(0xff0f766e), Color(0xfff97316)],
    strokeWidth: 2.0,
    close: true,
  );
}
