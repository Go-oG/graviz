import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart' hide Stack;
import 'package:material_ui/material_ui.dart' show Colors;

import '../../../data/sfo_daily_temperature.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

// 迁移自 D3 的旧金山机场每日气温径向面积图
// https://observablehq.com/@d3/radial-area-chart/2
final radialAreaExample = ExampleItem.of(
  '径向面积图 · 旧金山气温',
  'assets/previews/charts/area/radial_area.png',
  sourceCode: exampleSources['charts/area/radial_area.dart']!,
  builder: (_) => const _RadialArea(),
);

const _size = 928.0;
const _innerRadius = _size / 5;
const _outerRadius = _size / 2 - 10;
const _yearLength = 366 - 1 / Duration.millisecondsPerDay;
const _steelBlue = Color(0xFF4682B4);
const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
final _minTemperature = sfoDailyTemperatures.map((day) => day.recordLow).reduce(math.min);
final _maxTemperature = sfoDailyTemperatures.map((day) => day.recordHigh).reduce(math.max);

final _chart = _buildChart();

ChartOption _buildChart() {
  final data = ConstDataProvider(sfoDailyTemperatures);
  final day = Encoder<SfoDailyTemperature>.of(
    dim: Dim.x,
    fieldName: 'day',
    accessor: (day, _) => day.dayIndex,
    scale: const ScaleSpec(domains: [0, _yearLength], start0: false, nice: false),
  );
  const radius = ScaleSpec(domains: [_innerRadius, _outerRadius], start0: false, nice: false);

  AreaMark<SfoDailyTemperature> band(
    double Function(SfoDailyTemperature) low,
    double Function(SfoDailyTemperature) high,
    Color color,
  ) => AreaMark(
    dataProvider: data,
    closed: true,
    encoders: [
      day,
      Encoder.of(
        dim: Dim.y,
        accessor: (day, _) => [_radius(low(day)), _radius(high(day))],
        scale: radius,
      ),
      Encoder.valueOf(
        dim: Dim.style,
        value: PaintStyle.fill(fillColor: color.withValues(alpha: 0.2)),
      ),
    ],
  );

  return ChartOption(
    padding: EdgeInsets.zero,
    animation: AnimationSpec.none,
    legend: const Legend(show: false),
    toolTip: null,
    interactions: const [],
    coord: [
      Polar(
        innerRadius: const Num.fixed(_innerRadius),
        outerRadius: const Num.fixed(_outerRadius),
        axisStyles: const [AxisSpec.ofX(enable: false), AxisSpec.ofY(enable: false)],
      ),
    ],
    marks: [
      band((day) => day.recordLow, (day) => day.recordHigh, const Color(0xFFB0C4DE)),
      band((day) => day.meanLow, (day) => day.meanHigh, _steelBlue),
      LineMark<SfoDailyTemperature>(
        dataProvider: data,
        closed: true,
        encoders: [
          day,
          Encoder.of(dim: Dim.y, accessor: (day, _) => _radius(day.average), scale: radius),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(
              strokeColor: _steelBlue,
              strokeWidth: 1.5,
              strokeJoin: StrokeJoin.round,
              strokeCap: StrokeCap.round,
            ),
          ),
        ],
      ),
    ],
  );
}

class _RadialArea extends StatelessWidget {
  const _RadialArea();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox.square(
          dimension: _size,
          child: IgnorePointer(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Chart(_chart),
                const CustomPaint(painter: _RadialAxes()),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

double _angle(DateTime date) =>
    date.difference(DateTime.utc(2000)).inDays / _yearLength * 2 * math.pi;

// d3.scaleRadial 在线性插值半径的平方后开方，保证面积与数值成比例
double _radius(double value) {
  final t = (value - _minTemperature) / (_maxTemperature - _minTemperature);
  return math.sqrt(
    _innerRadius * _innerRadius + t * (_outerRadius * _outerRadius - _innerRadius * _innerRadius),
  );
}

Offset _point(double angle, double radius) =>
    Offset(radius * math.sin(angle), -radius * math.cos(angle));

class _RadialAxes extends CustomPainter {
  const _RadialAxes();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    _paintMonths(canvas);
    _paintTemperatures(canvas);
    canvas.restore();
  }

  void _paintMonths(Canvas canvas) {
    final grid = Paint()
      ..color = Colors.black.withValues(alpha: 0.2)
      ..strokeWidth = 1;
    for (var month = 1; month <= 12; month++) {
      var angle = _angle(DateTime.utc(2000, month));
      canvas.drawLine(_point(angle, _innerRadius), _point(angle, _outerRadius), grid);
      angle += 6 / _innerRadius;
      // 月份文字沿内圆周排布，避免将月份当作等间隔类别
      for (final character in _months[month - 1].split('')) {
        final painter = _textPainter(character);
        final half = painter.width / (2 * _innerRadius);
        final point = _point(angle + half, _innerRadius);
        canvas.save();
        canvas.translate(point.dx, point.dy);
        canvas.rotate(angle + half);
        final baseline = painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
        painter.paint(canvas, Offset(-painter.width / 2, -baseline));
        canvas.restore();
        angle += 2 * half;
        painter.dispose();
      }
    }
  }

  void _paintTemperatures(Canvas canvas) {
    final ticks = TickMethods.d3Ticks.ticks(_minTemperature, _maxTemperature, 10).reversed.toList();
    final grid = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.black.withValues(alpha: 0.2)
      ..strokeWidth = 1;
    for (var i = 0; i < ticks.length; i++) {
      final radius = _radius(ticks[i].toDouble());
      canvas.drawCircle(Offset.zero, radius, grid);
      final label = '${ticks[i].toStringAsFixed(0)}${i == 0 ? '°F' : ''}';
      for (final y in [-radius, radius]) {
        final halo = _textPainter(
          label,
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..color = Colors.white,
        );
        final text = _textPainter(label);
        final offset = Offset(-text.width / 2, y - text.height / 2);
        halo.paint(canvas, offset);
        text.paint(canvas, offset);
        halo.dispose();
        text.dispose();
      }
    }
  }

  TextPainter _textPainter(String text, {Paint? foreground}) => TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        color: foreground == null ? Colors.black : null,
        foreground: foreground,
        fontSize: 10,
        fontFamily: 'NotoSansSC',
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  bool shouldRepaint(covariant _RadialAxes oldDelegate) => false;
}
