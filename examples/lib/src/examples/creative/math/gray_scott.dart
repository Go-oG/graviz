import 'dart:math' as math;
import 'dart:typed_data';

import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final grayScottExample = ExampleItem(
  'Gray-Scott 反应扩散',
  'assets/previews/creative/math/gray_scott.png',
  sourceCode: exampleSources['creative/math/gray_scott.dart']!,
  option: _grayScott(),
);

ChartOption _grayScott() {
  const width = 82;
  const height = 82;
  const steps = 820;
  const du = 0.16;
  const dv = 0.08;
  const feed = 0.0367;
  const kill = 0.0649;
  final total = width * height;
  var u = Float64List(total)..fillRange(0, total, 1);
  var v = Float64List(total);
  var nextU = Float64List(total);
  var nextV = Float64List(total);

  for (var y = height ~/ 2 - 7; y <= height ~/ 2 + 7; y++) {
    for (var x = width ~/ 2 - 7; x <= width ~/ 2 + 7; x++) {
      final i = y * width + x;
      u[i] = 0.5;
      v[i] = 0.25;
    }
  }
  for (var y = 18; y < 28; y++) {
    for (var x = 52; x < 62; x++) {
      final i = y * width + x;
      u[i] = 0.45;
      v[i] = 0.35;
    }
  }

  for (var step = 0; step < steps; step++) {
    for (var y = 0; y < height; y++) {
      final ym = (y - 1 + height) % height;
      final yp = (y + 1) % height;
      for (var x = 0; x < width; x++) {
        final xm = (x - 1 + width) % width;
        final xp = (x + 1) % width;
        final i = y * width + x;
        final lapU =
            -u[i] +
            0.2 * (u[y * width + xm] + u[y * width + xp] + u[ym * width + x] + u[yp * width + x]) +
            0.05 *
                (u[ym * width + xm] + u[ym * width + xp] + u[yp * width + xm] + u[yp * width + xp]);
        final lapV =
            -v[i] +
            0.2 * (v[y * width + xm] + v[y * width + xp] + v[ym * width + x] + v[yp * width + x]) +
            0.05 *
                (v[ym * width + xm] + v[ym * width + xp] + v[yp * width + xm] + v[yp * width + xp]);
        final uvv = u[i] * v[i] * v[i];
        nextU[i] = u[i] + du * lapU - uvv + feed * (1 - u[i]);
        nextV[i] = v[i] + dv * lapV + uvv - (feed + kill) * v[i];
      }
    }
    final oldU = u;
    final oldV = v;
    u = nextU;
    v = nextV;
    nextU = oldU;
    nextV = oldV;
  }

  var minV = double.infinity;
  var maxV = -double.infinity;
  for (final value in v) {
    if (value < minV) minV = value;
    if (value > maxV) maxV = value;
  }
  final span = math.max(1e-9, maxV - minV);
  final colors = Uint32List(total);
  const palette = [0xffffffff, 0xffbbf7d0, 0xff22c55e, 0xff0f766e, 0xff111827];
  for (var i = 0; i < total; i++) {
    colors[i] = paletteColor((v[i] - minV) / span, palette);
  }
  return buildHeatmapOption(HeatmapData(width: width, height: height, argb: colors));
}
