import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final gaugeCustomStyleExample = ExampleItem(
  '完全自定义样式的仪表盘',
  'assets/previews/charts/gauge/gauge_custom_style.png',
  sourceCode: exampleSources['charts/gauge/gauge_custom_style.dart']!,
  option: gaugeOption(
    referenceSize: const Size(1280, 960),
    center: const Offset(640, 480),
    radius: 372,
    value: 285,
    ticks: const GaugeTicks(
      startOffset: 25,
      length: 24,
      width: 8,
      labelOffset: 81,
      labelStyle: TextStyle(fontFamily: 'NotoSansSC', fontSize: 36, fontWeight: FontWeight.w800),
      colors: {
        0: Color(0xFFF5A0BC),
        100: Color(0xFFFFA1A8),
        200: Color(0xFFF4B59E),
        300: Color(0xFFEDD26D),
        400: Color(0xFF73D8E8),
      },
      labelOutline: Color(0xFFECEAEC),
    ),
    track: _drawTrack,
    pointer: _drawPointer,
    readout: _drawReadout,
  ),
);

const _pink = Color(0xFFFF659A);
const _glow = Color(0xFFFF5596);
const _rim = Color(0xFFF7F4F8);
const _bands = [
  GaugeBand(100, _pink),
  GaugeBand(200, Color(0xFFFF884E)),
  GaugeBand(300, Color(0xFFFFD346)),
  GaugeBand(400, Color(0xFF7DC780)),
];

void _drawTrack(Canvas canvas, Rect arc, double _, double maximum) {
  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  drawGaugeArc(
    canvas,
    arc,
    paint
      ..strokeWidth = 55
      ..color = _glow.withAlpha(42)
      ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 8),
  );
  drawGaugeArc(
    canvas,
    arc,
    paint
      ..strokeWidth = 48
      ..color = _rim
      ..maskFilter = null,
  );
  drawGaugeBands(
    canvas,
    arc,
    maximum,
    [for (final band in _bands) GaugeBand(band.end, Color.alphaBlend(band.color.withAlpha(20), _rim))],
    width: 32,
    rounded: true,
  );
  drawGaugeBands(canvas, arc, maximum, _bands, width: 16, rounded: true, dividerWidth: 8);
}

void _drawPointer(Canvas canvas) {
  final pointer = Path()
    ..moveTo(0, -14)
    ..lineTo(166, -24)
    ..lineTo(239, 0)
    ..lineTo(166, 24)
    ..lineTo(0, 14)
    ..close();
  final glow = Paint()
    ..color = _glow.withAlpha(175)
    ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 8);
  canvas.drawCircle(Offset.zero, 34, glow);
  canvas.drawPath(pointer, glow);
  canvas.drawPath(
    pointer,
    Paint()
      ..shader = const LinearGradient(
        colors: [_pink, Color(0xFFBD4472), Color(0xFF755BE2)],
        stops: [0, 0.58, 1],
      ).createShader(const Rect.fromLTWH(0, -24, 239, 48)),
  );
  final facet = Path()
    ..moveTo(120, 0)
    ..lineTo(171, 13)
    ..lineTo(239, 0)
    ..close();
  canvas.drawPath(facet, Paint()..color = const Color(0x668FB3FF));
  canvas.drawCircle(Offset.zero, 30, Paint()..color = const Color(0xFF925CF5));
  canvas.drawCircle(Offset.zero, 22, Paint()..color = const Color(0xFFFDE7EE));
  canvas.drawCircle(Offset.zero, 18, Paint()..color = const Color(0xFF0F0F1E));
}

void _drawReadout(Canvas canvas, double value, double maximum, double _) {
  final percent = (value / maximum * 100).toStringAsFixed(1);
  drawGaugeText(
    canvas,
    value.toStringAsFixed(0),
    const Offset(0, 130),
    _readoutStyle(const Color(0xFF24D2D4), const Color(0xFF83D77D)),
  );
  drawGaugeText(
    canvas,
    '$percent%',
    const Offset(0, 194),
    _readoutStyle(const Color(0xFFD7D52A), const Color(0xFFFFCB08)),
  );
  drawGaugeText(
    canvas,
    'EXCELLENT',
    const Offset(0, 258),
    _readoutStyle(const Color(0xFFFFA240), const Color(0xFFFF788A)),
  );
}

TextStyle _readoutStyle(Color top, Color bottom) => TextStyle(
  fontFamily: 'NotoSansSC',
  fontSize: 48,
  fontWeight: FontWeight.w700,
  shadows: const [
    Shadow(color: Color(0xBBFF5596), blurRadius: 15),
    Shadow(color: Color(0x66FF5596), blurRadius: 24),
  ],
  foreground: Paint()..shader = ui.Gradient.linear(const Offset(0, -16), const Offset(0, 18), [top, bottom]),
);
