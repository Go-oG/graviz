import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final guillocheExample = ExampleItem(
  'Guilloché 防伪纹',
  'assets/previews/creative/math/guilloche.png',
  sourceCode: exampleSources['creative/math/guilloche.dart']!,
  option: _guilloche(),
);

ChartOption _guilloche() {
  const radius = 1.0;
  const wave = 0.25;
  const detail = 0.15;
  const m = 12.0;
  const n = 37.0;
  final points = sampleParametric(7200, 0, mathTau * n, (t) {
    final base = radius + wave * math.sin(m * t);
    return Offset(
      base * math.cos(t) + detail * math.cos(n * t),
      base * math.sin(t) + detail * math.sin(n * t),
    );
  });
  return buildPathOption(
    points,
    colors: const [Color(0xffdc2626), Color(0xfff59e0b), Color(0xff059669), Color(0xff2563eb)],
    strokeWidth: 1.25,
    close: true,
  );
}
