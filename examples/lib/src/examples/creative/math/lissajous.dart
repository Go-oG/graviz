import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final lissajousExample = ExampleItem(
  '李萨如曲线',
  'assets/previews/creative/math/lissajous.png',
  sourceCode: exampleSources['creative/math/lissajous.dart']!,
  option: _lissajous(),
);

ChartOption _lissajous() {
  final points = sampleParametric(1400, 0, mathTau, (t) {
    return Offset(math.sin(3 * t + math.pi / 2), math.sin(2 * t));
  });
  return buildPathOption(
    points,
    colors: const [Color(0xff0f766e), Color(0xff2563eb), Color(0xffe11d48)],
    strokeWidth: 2.1,
    close: true,
  );
}
