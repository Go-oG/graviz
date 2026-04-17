import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final phyllotaxisExample = ExampleItem(
  '黄金角植物排列',
  'assets/previews/creative/math/phyllotaxis.png',
  sourceCode: exampleSources['creative/math/phyllotaxis.dart']!,
  option: _phyllotaxis(),
);

ChartOption _phyllotaxis() {
  const count = 1800;
  const goldenAngle = 137.507764 * math.pi / 180;
  final points = Float32List(count * 2);
  for (var n = 0; n < count; n++) {
    final theta = n * goldenAngle;
    final r = math.sqrt(n);
    final j = n * 2;
    points[j] = r * math.cos(theta);
    points[j + 1] = r * math.sin(theta);
  }
  return buildPointOption(points, color: const Color(0xcc0f766e), pointSize: 2.0, padding: 18);
}
