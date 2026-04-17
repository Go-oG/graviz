import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final aizawaExample = ExampleItem(
  'Aizawa 吸引子投影',
  'assets/previews/creative/math/aizawa.png',
  sourceCode: exampleSources['creative/math/aizawa.dart']!,
  option: _aizawa(),
);

ChartOption _aizawa() {
  const count = 9800;
  const warmup = 500;
  const a = 0.95;
  const b = 0.7;
  const c = 0.6;
  const d = 3.5;
  const e = 0.25;
  const f = 0.1;
  const dt = 0.006;
  var x = 0.1;
  var y = 0.0;
  var z = 0.0;
  final points = Float32List(count * 2);
  var out = 0;
  for (var i = 0; i < count + warmup; i++) {
    final dx = (z - b) * x - d * y;
    final dy = d * x + (z - b) * y;
    final dz = c + a * z - z * z * z / 3 - (x * x + y * y) * (1 + e * z) + f * z * x * x * x;
    x += dx * dt;
    y += dy * dt;
    z += dz * dt;
    if (i >= warmup) {
      final j = out * 2;
      points[j] = x + z * 0.18;
      points[j + 1] = y - z * 0.24;
      out++;
    }
  }
  return buildPathOption(
    points,
    colors: const [Color(0xff7c2d12), Color(0xff16a34a), Color(0xff0891b2)],
    strokeWidth: 1.25,
    padding: 22,
  );
}
