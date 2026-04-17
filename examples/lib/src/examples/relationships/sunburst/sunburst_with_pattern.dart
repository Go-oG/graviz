import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final sunburstWithPatternExample = ExampleItem(
  '旭日图自定义纹理',
  'assets/previews/relationships/sunburst/sunburst_with_pattern.png',
  sourceCode: exampleSources['relationships/sunburst/sunburst_with_pattern.dart']!,
  option: shared.sunburstChart(style: _style),
);

const _colors = [Color(0xFFEDC9AE), Color(0xFFF58C7A), Color(0xFFF3E675), Color(0xFFEBB65B), Color(0xFF78D6C6)];

PaintStyle _style(shared.SunburstNode node, int index) {
  final color = shared.fadeWithDepth(_colors[index % _colors.length], node.depth);
  final light = Color.lerp(color, const Color(0xFFFFFFFF), 0.34)!;
  return shared.sunburstFill(color).copyWith(fillGradient: _Stripes([color, color, light, light]));
}

class _Stripes extends Gradient {
  const _Stripes(List<Color> colors) : super(colors: colors, stops: const [0, 0.5, 0.5, 1]);

  @override
  ui.Shader createShader(Rect rect, {ui.TextDirection? textDirection}) {
    return ui.Gradient.linear(Offset.zero, const Offset(-4, 6.9), colors, stops, ui.TileMode.repeated);
  }

  @override
  _Stripes scale(double factor) => _Stripes([for (final color in colors) Color.lerp(null, color, factor)!]);

  @override
  _Stripes withOpacity(double opacity) => _Stripes([for (final color in colors) color.withValues(alpha: opacity)]);
}
