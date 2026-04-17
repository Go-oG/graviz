import 'dart:typed_data';

import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final newtonFractalExample = ExampleItem(
  'Newton 分形',
  'assets/previews/creative/math/newton_fractal.png',
  sourceCode: exampleSources['creative/math/newton_fractal.dart']!,
  option: _newtonFractal(),
);

ChartOption _newtonFractal() {
  const width = 96;
  const height = 96;
  const maxIter = 32;
  final colors = Uint32List(width * height);
  const roots = [(1.0, 0.0), (-0.5, 0.8660254037844386), (-0.5, -0.8660254037844386)];
  const rootColors = [0xffdc2626, 0xff0f766e, 0xff2563eb];
  var index = 0;
  for (var py = 0; py < height; py++) {
    final zi0 = -1.45 + py / (height - 1) * 2.9;
    for (var px = 0; px < width; px++) {
      var zr = -1.45 + px / (width - 1) * 2.9;
      var zi = zi0;
      var iter = 0;
      for (; iter < maxIter; iter++) {
        final z2r = zr * zr - zi * zi;
        final z2i = 2 * zr * zi;
        final z3r = z2r * zr - z2i * zi;
        final z3i = z2r * zi + z2i * zr;
        final fr = z3r - 1;
        final fi = z3i;
        final dr = 3 * z2r;
        final di = 3 * z2i;
        final denom = dr * dr + di * di;
        if (denom < 1e-10) {
          break;
        }
        zr -= (fr * dr + fi * di) / denom;
        zi -= (fi * dr - fr * di) / denom;
        if (_distance2ToClosestRoot(zr, zi, roots) < 1e-8) {
          break;
        }
      }
      final rootIndex = _closestRootIndex(zr, zi, roots);
      final strength = 0.32 + 0.68 * (1 - iter / maxIter).clamp(0.0, 1.0).toDouble();
      colors[index++] = lerpArgb(0xff111827, rootColors[rootIndex], strength);
    }
  }
  return buildHeatmapOption(HeatmapData(width: width, height: height, argb: colors));
}

double _distance2ToClosestRoot(double zr, double zi, List<(double, double)> roots) {
  var best = double.infinity;
  for (final root in roots) {
    final dx = zr - root.$1;
    final dy = zi - root.$2;
    final d2 = dx * dx + dy * dy;
    if (d2 < best) {
      best = d2;
    }
  }
  return best;
}

int _closestRootIndex(double zr, double zi, List<(double, double)> roots) {
  var best = double.infinity;
  var bestIndex = 0;
  for (var i = 0; i < roots.length; i++) {
    final dx = zr - roots[i].$1;
    final dy = zi - roots[i].$2;
    final d2 = dx * dx + dy * dy;
    if (d2 < best) {
      best = d2;
      bestIndex = i;
    }
  }
  return bestIndex;
}
