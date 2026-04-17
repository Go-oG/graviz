import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final barnsleyFernExample = ExampleItem(
  'Barnsley 蕨',
  'assets/previews/creative/math/barnsley_fern.png',
  sourceCode: exampleSources['creative/math/barnsley_fern.dart']!,
  option: _barnsleyFern(),
);

ChartOption _barnsleyFern() {
  const count = 62000;
  final random = math.Random(7);
  final points = Float32List(count * 2);
  var x = 0.0;
  var y = 0.0;
  for (var i = 0; i < count; i++) {
    final p = random.nextDouble();
    double nx;
    double ny;
    if (p < 0.01) {
      nx = 0;
      ny = 0.16 * y;
    } else if (p < 0.86) {
      nx = 0.85 * x + 0.04 * y;
      ny = -0.04 * x + 0.85 * y + 1.6;
    } else if (p < 0.93) {
      nx = 0.20 * x - 0.26 * y;
      ny = 0.23 * x + 0.22 * y + 1.6;
    } else {
      nx = -0.15 * x + 0.28 * y;
      ny = 0.26 * x + 0.24 * y + 0.44;
    }
    x = nx;
    y = ny;
    final j = i * 2;
    points[j] = x;
    points[j + 1] = y;
  }
  return buildPointOption(points, color: const Color(0x9a15803d), pointSize: 0.9, padding: 16);
}
