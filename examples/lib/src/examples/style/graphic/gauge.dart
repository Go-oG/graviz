import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

const _maximum = 400;
const _startAngle = math.pi * 0.9;
const _sweepAngle = math.pi * 1.2;
const _colors = [Color(0xff34b493), Color(0xffd7c45a), Color(0xffff7649)];

final gaugeExample = ExampleItem(
  '配置线性渐变-仪表盘',
  'assets/previews/style/graphic/gauge.png',
  sourceCode: exampleSources['style/graphic/gauge.dart']!,
  option: ChartOption.custom(
    marks: [
      ShapeMark<int>(
        dataProvider: ConstDataProvider(const [159]),
        encoders: const [],
        xFun: (_, _) => const Num.percent(0.5),
        yFun: (_, _) => const Num.percent(0.5),
        animation: AnimationSpec.none,
        tileCache: false,
        shapeBuilder: (view, _, desc) {
          final size = view.size;
          final value = (desc.datum!.origin as int).clamp(0, _maximum);
          return CustomShape(
            shapeSize: size,
            position: size.center(Offset.zero),
            drawCall: (canvas, _, _, _, _) => _drawGauge(canvas, size, value),
          );
        },
      ),
    ],
    interactions: Interactions.none,
  ),
);

void _drawGauge(Canvas2 canvas, Size size, int value) {
  const reference = Size(640, 350);
  final scale = math.min(size.width / reference.width, size.height / reference.height);
  if (scale <= 0) return;
  final origin = size.center(Offset.zero);
  const radius = 131.0;
  const dial = Rect.fromLTWH(-radius, -radius, radius * 2, radius * 2);
  canvas
    ..save()
    ..translate(origin.dx, origin.dy)
    ..scale(scale);
  canvas.drawArc(
    dial,
    _startAngle,
    _sweepAngle,
    false,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11
      ..shader = const SweepGradient(
        endAngle: _sweepAngle,
        colors: _colors,
        transform: GradientRotation(_startAngle),
      ).createShader(dial),
  );

  final tickPaint = Paint()..color = const Color(0xffbcbcbc);
  for (var tick = 0; tick <= _maximum; tick += 100) {
    final angle = _angleAt(tick);
    final unit = Offset(math.cos(angle), math.sin(angle));
    canvas.drawLine(unit * 139, unit * 143, tickPaint);
    _drawText(
      canvas,
      '$tick',
      unit * 153,
      const TextStyle(fontSize: 12, color: Color(0xff999999), fontFamily: 'NotoSansSC'),
      angle - math.pi * 1.5,
    );
  }

  final angle = _angleAt(value);
  final tip = Offset(math.cos(angle), math.sin(angle)) * 102;
  final needle = Paint()
    ..strokeWidth = 4
    ..strokeCap = StrokeCap.round
    ..shader = LinearGradient(
      colors: _colors.take(2).toList(),
      end: Alignment.centerRight,
    ).createShader(const Rect.fromLTWH(-14, -14, 28, 28));
  final shaft = Paint()
    ..strokeWidth = 4
    ..strokeCap = StrokeCap.round
    ..shader = ui.Gradient.linear(tip, Offset.zero, _colors.take(2).toList());
  canvas.drawLine(tip, tip / 10, shaft);
  canvas.drawCircle(Offset.zero, 10, needle..style = PaintingStyle.stroke);
  _drawText(
    canvas,
    '得分: $value\n占比: ${(value / _maximum * 100).toStringAsFixed(2)}%',
    const Offset(0, 34),
    const TextStyle(
      fontSize: 20,
      height: 1.12,
      fontWeight: FontWeight.w700,
      color: Color(0xff929292),
      fontFamily: 'NotoSansSC',
    ),
  );
  canvas.restore();
}

double _angleAt(int value) => _startAngle + _sweepAngle * value / _maximum;

void _drawText(Canvas2 canvas, String text, Offset position, TextStyle style, [double angle = 0]) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout();
  canvas
    ..save()
    ..translate(position.dx, position.dy)
    ..rotate(angle);
  painter.paint(canvas.canvas, painter.size.center(Offset.zero) * -1);
  canvas.restore();
  painter.dispose();
}
