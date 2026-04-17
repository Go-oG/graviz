import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final lorenzExample = ExampleItem(
  'Lorenz 吸引子投影',
  'assets/previews/creative/math/lorenz.png',
  sourceCode: exampleSources['creative/math/lorenz.dart']!,
  option: _lorenz(),
);

ChartOption _lorenz() {
  const count = 8800;
  const warmup = 300;
  const sigma = 10.0;
  const rho = 28.0;
  const beta = 8.0 / 3.0;
  const dt = 0.006;
  var x = 0.1;
  var y = 0.0;
  var z = 0.0;
  final points = Float32List(count * 2);
  var out = 0;
  for (var i = 0; i < count + warmup; i++) {
    final dx = sigma * (y - x);
    final dy = x * (rho - z) - y;
    final dz = x * y - beta * z;
    x += dx * dt;
    y += dy * dt;
    z += dz * dt;
    if (i >= warmup) {
      final j = out * 2;
      points[j] = x;
      points[j + 1] = z;
      out++;
    }
  }
  return buildPathOption(
    points,
    colors: const [Color(0xff1d4ed8), Color(0xff0f766e), Color(0xfff97316)],
    strokeWidth: 1.35,
    padding: 20,
  );
}
