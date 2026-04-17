import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final thomasExample = ExampleItem(
  'Thomas 吸引子投影',
  'assets/previews/creative/math/thomas.png',
  sourceCode: exampleSources['creative/math/thomas.dart']!,
  option: _thomas(),
);

ChartOption _thomas() {
  const count = 7600;
  const warmup = 200;
  const b = 0.208186;
  const dt = 0.045;
  var x = 0.1;
  var y = 0.0;
  var z = 0.0;
  final points = Float32List(count * 2);
  var out = 0;
  for (var i = 0; i < count + warmup; i++) {
    final dx = math.sin(y) - b * x;
    final dy = math.sin(z) - b * y;
    final dz = math.sin(x) - b * z;
    x += dx * dt;
    y += dy * dt;
    z += dz * dt;
    if (i >= warmup) {
      final j = out * 2;
      points[j] = x + z * 0.35;
      points[j + 1] = y - z * 0.25;
      out++;
    }
  }
  return buildPathOption(
    points,
    colors: const [Color(0xff0f766e), Color(0xffa16207), Color(0xffbe123c)],
    strokeWidth: 1.35,
    padding: 22,
  );
}
