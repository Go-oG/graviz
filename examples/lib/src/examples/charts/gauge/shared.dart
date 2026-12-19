import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

const _startAngle = math.pi * 0.9;
const _sweepAngle = math.pi * 1.2;
const gaugeGreen = Color(0xFF30BF78);
const gaugeGray = Color(0xFFD2D2D2);
const gaugeReadoutStyle = TextStyle(color: Color(0xFF888888), fontFamily: 'NotoSansSC', fontWeight: FontWeight.w700);

typedef GaugeTrack = void Function(Canvas canvas, Rect arc, double value, double maximum);
typedef GaugePointer = void Function(Canvas canvas);
typedef GaugeReadout = void Function(Canvas canvas, double value, double maximum, double scale);

ChartOption gaugeOption({
  required Size referenceSize,
  required Offset center,
  required double radius,
  required double value,
  double maximum = 400,
  GaugeTicks ticks = const GaugeTicks(),
  required GaugeTrack track,
  required GaugePointer pointer,
  required GaugeReadout readout,
}) {
  assert(maximum.isFinite && maximum > 0);
  return ChartOption.custom(
    marks: [
      ShapeMark<double>(
        dataProvider: ConstDataProvider([value]),
        encoders: const [],
        xFun: (_, _) => const Num.percent(0.5),
        yFun: (_, _) => const Num.percent(0.5),
        animation: AnimationSpec.none,
        tileCache: false,
        shapeBuilder: (view, _, desc) {
          final score = desc.datum?.origin;
          if (score is! double) return null;
          final size = view.size;
          return CustomShape(
            shapeSize: size,
            position: size.center(Offset.zero),
            drawCall: (surface, _, _, _, size) {
              final scale = math.min(size.width / referenceSize.width, size.height / referenceSize.height);
              if (scale <= 0) return;

              // 按比例缩放整个表盘，保持窄屏上的圆弧、指针和文字对齐
              final origin = size.center(Offset.zero) - referenceSize.center(Offset.zero) * scale + center * scale;
              final canvas = surface.canvas;
              canvas
                ..save()
                ..translate(origin.dx, origin.dy)
                ..scale(scale);

              final arc = Rect.fromCircle(center: Offset.zero, radius: radius);
              track(canvas, arc, score, maximum);
              ticks.draw(canvas, radius, maximum, scale);
              canvas
                ..save()
                ..rotate(_angleAt(score, maximum));
              pointer(canvas);
              canvas.restore();
              readout(canvas, score, maximum, scale);
              canvas.restore();
            },
          );
        },
      ),
    ],
    interactions: Interactions.none,
  );
}

double _angleAt(double value, double maximum) => _startAngle + _sweepAngle * (value / maximum).clamp(0, 1);

Offset _pointAt(double angle, double radius) => Offset(math.cos(angle) * radius, math.sin(angle) * radius);

class GaugeTicks {
  final int interval;
  final double startOffset;
  final double length;
  final double width;
  final double labelOffset;
  final Color tickColor;
  final TextStyle labelStyle;
  final Map<int, Color> colors;
  final Color? labelOutline;

  const GaugeTicks({
    this.interval = 100,
    this.startOffset = 17,
    this.length = 4,
    this.width = 1,
    this.labelOffset = 32,
    this.tickColor = const Color(0xFFAAAAAA),
    this.labelStyle = const TextStyle(color: Color(0xFF93979B), fontFamily: 'NotoSansSC', fontSize: 12),
    this.colors = const {},
    this.labelOutline,
  }) : assert(interval > 0);

  void draw(Canvas canvas, double radius, double maximum, double scale) {
    final paint = Paint()..strokeWidth = width;
    final fontSize = labelStyle.fontSize ?? 12.0;
    final scaledFontSize = math.max(fontSize, math.min(10 / scale, 36.0));
    final labelRadius = radius + labelOffset + (scaledFontSize - fontSize) / 2;
    for (var value = 0; value <= maximum; value += interval) {
      final angle = _angleAt(value.toDouble(), maximum);
      final color = colors[value];
      final start = radius + startOffset;
      canvas.drawLine(_pointAt(angle, start), _pointAt(angle, start + length), paint..color = color ?? tickColor);

      final rotation = (angle + math.pi) % math.pi - math.pi / 2;
      drawGaugeText(
        canvas,
        value.toString(),
        _pointAt(angle, labelRadius),
        labelStyle.copyWith(color: color, fontSize: scaledFontSize),
        rotation: rotation,
        outline: labelOutline,
      );
    }
  }
}

class GaugeBand {
  final double end;
  final Color color;

  const GaugeBand(this.end, this.color);
}

void drawGaugeArc(Canvas canvas, Rect arc, Paint paint) => canvas.drawArc(arc, _startAngle, _sweepAngle, false, paint);

void drawGaugeBands(
  Canvas canvas,
  Rect arc,
  double maximum,
  List<GaugeBand> bands, {
  required double width,
  bool rounded = false,
  double dividerWidth = 0,
}) {
  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = rounded ? StrokeCap.round : StrokeCap.butt;

  // 从末段向起点绘制，使圆头连接处的描边覆盖下一段色带
  for (var i = bands.length - 1; i >= 0; i--) {
    final band = bands[i];
    final start = i == 0 ? _startAngle : _angleAt(bands[i - 1].end, maximum);
    final end = _angleAt(band.end, maximum);
    if (end <= start) continue;
    if (dividerWidth > 0 && i < bands.length - 1) {
      canvas.drawCircle(
        arc.center + _pointAt(end, arc.width / 2),
        width / 2 + dividerWidth,
        Paint()..color = const Color(0xFFFFFFFF),
      );
    }
    canvas.drawArc(arc, start, end - start, false, paint..color = band.color);
  }
}

void drawGaugeProgress(
  Canvas canvas,
  Rect arc,
  double value,
  double maximum, {
  required double width,
  required Color color,
  Color background = gaugeGray,
}) => drawGaugeBands(canvas, arc, maximum, [GaugeBand(value, color), GaugeBand(maximum, background)], width: width);

GaugePointer gaugeNeedle({
  required double length,
  required double width,
  required double hubRadius,
  required Color color,
}) => (canvas) {
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;
  canvas.drawLine(Offset(hubRadius, 0), Offset(length, 0), paint);
  canvas.drawCircle(Offset.zero, hubRadius, paint);
};

void drawGaugeText(
  Canvas canvas,
  String text,
  Offset position,
  TextStyle style, {
  double rotation = 0,
  Color? outline,
}) {
  final painter = TextPainter(textDirection: TextDirection.ltr, textAlign: TextAlign.center);
  canvas
    ..save()
    ..translate(position.dx, position.dy)
    ..rotate(rotation);

  if (outline != null) {
    painter.text = TextSpan(
      text: text,
      style: style.copyWith(
        shadows: const [],
        foreground: Paint()
          ..color = outline
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeJoin = StrokeJoin.round,
      ),
    );
    painter.layout();
    painter.paint(canvas, painter.size.center(Offset.zero) * -1);
  }
  painter.text = TextSpan(text: text, style: style);
  painter.layout();
  painter.paint(canvas, painter.size.center(Offset.zero) * -1);
  canvas.restore();
  painter.dispose();
}

void drawScoreAndPercent(
  Canvas canvas,
  double value,
  double maximum, {
  required double y,
  required double fontSize,
  required double scale,
  int percentDigits = 2,
}) {
  final score = value.toStringAsFixed(0);
  final percent = (value / maximum * 100).toStringAsFixed(percentDigits);
  drawGaugeText(
    canvas,
    '得分：$score\n占比：$percent%',
    Offset(0, y),
    gaugeReadoutStyle.copyWith(fontSize: math.max(fontSize, math.min(13 / scale, 42.0)), height: 1.15),
  );
}

ChartOption coloredGaugeOption({required double value, required List<GaugeBand> bands, bool rounded = false}) =>
    gaugeOption(
      referenceSize: rounded ? const Size(925, 577) : const Size(949, 601),
      center: rounded ? const Offset(449, 400) : const Offset(476.5, 416),
      radius: rounded ? 322 : 333,
      value: value,
      ticks: rounded ? const GaugeTicks(startOffset: 16, labelOffset: 33) : const GaugeTicks(),
      track: (canvas, arc, _, maximum) => drawGaugeBands(
        canvas,
        arc,
        maximum,
        bands,
        width: rounded ? 26 : 28,
        rounded: rounded,
        dividerWidth: rounded ? 2 : 0,
      ),
      pointer: gaugeNeedle(length: rounded ? 254 : 263, width: 4, hubRadius: 10, color: const Color(0xFFF46649)),
      readout: (canvas, value, maximum, scale) =>
          drawScoreAndPercent(canvas, value, maximum, y: 73, fontSize: 20, scale: scale),
    );
