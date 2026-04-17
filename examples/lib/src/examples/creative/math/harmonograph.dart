import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final harmonographExample = ExampleItem(
  '阻尼谐波曲线',
  'assets/previews/creative/math/harmonograph.png',
  sourceCode: exampleSources['creative/math/harmonograph.dart']!,
  option: _harmonograph(),
);

ChartOption _harmonograph() {
  final points = Float32List(9200 * 2);
  for (var i = 0; i < 9200; i++) {
    final t = i * 0.075;
    final x =
        math.sin(2.01 * t) * math.exp(-0.004 * t) +
        0.6 * math.sin(3.0 * t + math.pi / 2) * math.exp(-0.006 * t);
    final y =
        math.sin(3.0 * t + math.pi / 4) * math.exp(-0.005 * t) +
        0.6 * math.sin(2.0 * t) * math.exp(-0.007 * t);
    final j = i * 2;
    points[j] = x;
    points[j + 1] = y;
  }
  return buildPathOption(
    points,
    colors: const [Color(0xff7c2d12), Color(0xff16a34a), Color(0xff0891b2)],
    strokeWidth: 1.45,
  );
}
