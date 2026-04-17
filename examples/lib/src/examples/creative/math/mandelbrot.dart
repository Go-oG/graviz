import 'dart:math' as math;
import 'dart:typed_data';

import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final mandelbrotExample = ExampleItem(
  'Mandelbrot 集',
  'assets/previews/creative/math/mandelbrot.png',
  sourceCode: exampleSources['creative/math/mandelbrot.dart']!,
  option: _mandelbrot(),
);

ChartOption _mandelbrot() {
  const width = 96;
  const height = 96;
  const maxIter = 82;
  final colors = Uint32List(width * height);
  const palette = [0xff111827, 0xff0f766e, 0xfffacc15, 0xfff97316, 0xffffffff];
  var index = 0;
  for (var py = 0; py < height; py++) {
    final ci = -1.35 + py / (height - 1) * 2.7;
    for (var px = 0; px < width; px++) {
      final cr = -2.05 + px / (width - 1) * 3.05;
      var zr = 0.0;
      var zi = 0.0;
      var iter = 0;
      while (iter < maxIter && zr * zr + zi * zi <= 4) {
        final nextR = zr * zr - zi * zi + cr;
        zi = 2 * zr * zi + ci;
        zr = nextR;
        iter++;
      }
      colors[index++] = iter == maxIter
          ? 0xff111827
          : paletteColor(math.pow(iter / maxIter, 0.42).toDouble(), palette);
    }
  }
  return buildHeatmapOption(HeatmapData(width: width, height: height, argb: colors));
}
