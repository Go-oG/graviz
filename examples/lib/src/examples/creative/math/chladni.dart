import 'dart:math' as math;
import 'dart:typed_data';

import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final chladniExample = ExampleItem(
  'Chladni 克拉尼图案',
  'assets/previews/creative/math/chladni.png',
  sourceCode: exampleSources['creative/math/chladni.dart']!,
  option: _chladni(),
);

ChartOption _chladni() {
  const width = 104;
  const height = 104;
  const a = 5.0;
  const b = 3.0;
  final colors = Uint32List(width * height);
  const palette = [0xffffffff, 0xffd9f99d, 0xfff59e0b, 0xff0f766e, 0xff111827];
  var index = 0;
  for (var py = 0; py < height; py++) {
    final y = -1 + py / (height - 1) * 2;
    for (var px = 0; px < width; px++) {
      final x = -1 + px / (width - 1) * 2;
      final z =
          math.sin(a * math.pi * x) * math.sin(b * math.pi * y) -
          math.sin(b * math.pi * x) * math.sin(a * math.pi * y);
      final value = math.exp(-z.abs() * 48);
      colors[index++] = paletteColor(value, palette);
    }
  }
  return buildHeatmapOption(HeatmapData(width: width, height: height, argb: colors));
}
