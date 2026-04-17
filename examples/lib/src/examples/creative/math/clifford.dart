import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final cliffordExample = ExampleItem(
  'Clifford 吸引子',
  'assets/previews/creative/math/clifford.png',
  sourceCode: exampleSources['creative/math/clifford.dart']!,
  option: _clifford(),
);

ChartOption _clifford() {
  const count = 56000;
  const warmup = 600;
  const a = -1.4;
  const b = 1.6;
  const c = 1.0;
  const d = 0.7;
  var x = 0.0;
  var y = 0.0;
  final points = Float32List(count * 2);
  var out = 0;
  for (var i = 0; i < count + warmup; i++) {
    final nx = math.sin(a * y) + c * math.cos(a * x);
    final ny = math.sin(b * x) + d * math.cos(b * y);
    x = nx;
    y = ny;
    if (i >= warmup) {
      final j = out * 2;
      points[j] = x;
      points[j + 1] = y;
      out++;
    }
  }
  return buildPointOption(points, color: const Color(0x705b21b6), pointSize: 0.95, padding: 22);
}
