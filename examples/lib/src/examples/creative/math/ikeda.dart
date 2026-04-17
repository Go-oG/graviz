import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final ikedaExample = ExampleItem(
  'Ikeda 映射',
  'assets/previews/creative/math/ikeda.png',
  sourceCode: exampleSources['creative/math/ikeda.dart']!,
  option: _ikeda(),
);

ChartOption _ikeda() {
  const count = 52000;
  const warmup = 200;
  const u = 0.9;
  var x = 0.1;
  var y = 0.1;
  final points = Float32List(count * 2);
  var out = 0;
  for (var i = 0; i < count + warmup; i++) {
    final tn = 0.4 - 6 / (1 + x * x + y * y);
    final cosT = math.cos(tn);
    final sinT = math.sin(tn);
    final nx = 1 + u * (x * cosT - y * sinT);
    final ny = u * (x * sinT + y * cosT);
    x = nx;
    y = ny;
    if (i >= warmup) {
      final j = out * 2;
      points[j] = x;
      points[j + 1] = y;
      out++;
    }
  }
  return buildPointOption(points, color: const Color(0x7a0369a1), pointSize: 1.0, padding: 22);
}
