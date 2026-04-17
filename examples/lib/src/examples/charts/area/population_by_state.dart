import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart' hide Stack;
import 'package:material_ui/material_ui.dart' show Colors;

import '../../../data/historical_state_population.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

// 迁移自 D3 的美国各州人口占比面积图
// https://observablehq.com/@d3/u-s-population-by-state-1790-1990
final populationByStateExample = ExampleItem.of(
  '美国各州人口占比（1790–1990）',
  'assets/previews/charts/area/population_by_state.png',
  sourceCode: exampleSources['charts/area/population_by_state.dart']!,
  builder: (_) => const _PopulationByState(),
);

const _width = 928.0;
const _height = 780.0;
const _plot = Rect.fromLTRB(40, 10, 918, 690);

typedef _Population = ({HistoricalStatePopulation state, int year, int value});

int _daysSinceStart(int year) => DateTime.utc(year).difference(DateTime.utc(1790)).inDays;
final _lastDay = _daysSinceStart(1990);

ChartOption _buildChart(DataProvider<_Population> data) {
  final styles = [
    for (final color in Palette.schemeCategory10.take(censusDivisions.length))
      PaintStyle(
        fillColor: color.withValues(alpha: 0.8),
        strokeColor: _outlineOf(color),
        strokeWidth: 0.75,
      ),
  ];
  return ChartOption(
    padding: EdgeInsets.fromLTRB(
      _plot.left,
      _plot.top,
      _width - _plot.right,
      _height - _plot.bottom,
    ),
    animation: AnimationSpec.none,
    legend: const Legend(show: false),
    coord: [_PopulationCoord()],
    marks: [
      AreaMark<_Population>(
        dataProvider: data,
        transforms: const [StackMarkTransform(), NormalizeMarkTransform()],
        encoders: [
          Encoder.of(
            dim: Dim.x,
            fieldName: 'date',
            accessor: (row, _) => _daysSinceStart(row.year),
            scale: ScaleSpec(domains: [0, _lastDay], nice: false),
          ),
          Encoder.of(
            dim: Dim.y,
            fieldName: 'population',
            accessor: (row, _) => row.value,
            scale: const ScaleSpec(domains: [0, 1], nice: false),
          ),
          Encoder.of(dim: Dim.series, fieldName: 'state', accessor: (row, _) => row.state.name),
          Encoder.of(dim: Dim.style, accessor: (row, _) => styles[row.state.division]),
        ],
      ),
    ],
    toolTip: Tooltip(
      title: '',
      transitionDuration: Duration.zero,
      minWidth: 0,
      maxWidth: 212,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      boundaryMargin: const EdgeInsets.all(8),
      decoration: const BoxDecoration(
        color: Color(0xEE202124),
        borderRadius: BorderRadius.all(Radius.circular(4)),
      ),
      item: const FieldTooltipItemSpec(valueDim: Dim.series),
      itemDescStyle: const TextStyle(color: Color(0xFFFFFFFF), fontSize: 14),
      itemBuilder: (item, _) => Text(item.desc, style: item.descStyle),
    ),
    interactions: [_PopulationTooltip()],
  );
}

Color _outlineOf(Color color) {
  final lab = LABColor.fromColor(color);
  return LABColor(lab.l - 18, lab.a, lab.b).toColor();
}

class _PopulationTooltip extends TooltipInteraction {
  _PopulationTooltip()
    : super(wait: Duration.zero, events: const [TriggerEvent.hover, TriggerEvent.point]);

  @override
  void onPoint(Context context, PointerEvent event) {
    if (event is PointerDownEvent) {
      onHoverUpdate(context, GestureEvent(type: GestureType.point, rawEvent: event));
    }
  }
}

class _PopulationByState extends StatefulWidget {
  const _PopulationByState();

  @override
  State<_PopulationByState> createState() => _PopulationByStateState();
}

class _PopulationByStateState extends State<_PopulationByState> {
  final _data = ConstDataProvider(<_Population>[
    for (final state in historicalStatePopulations)
      for (final (index, value) in state.values.indexed)
        (state: state, year: 1790 + index * 10, value: value),
  ]);
  late final _chart = _buildChart(_data);

  @override
  void dispose() {
    _data.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: _width,
          height: _height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Chart(_chart),
              const IgnorePointer(child: CustomPaint(painter: _PopulationAxes())),
            ],
          ),
        ),
      ),
    ),
  );
}

class _PopulationCoord extends Cartesian {
  _PopulationCoord()
    : super(axisStyles: const [AxisSpec.ofX(enable: false), AxisSpec.ofY(enable: false)]);

  @override
  GridCoordView asCoordView(Context context) => _PopulationView(context, this);
}

class _PopulationView extends GridCoordView {
  _PopulationView(super.context, super.coord);

  @override
  void drawForeground(Canvas2 canvas) {
    super.drawForeground(canvas);
    canvas.save();
    canvas.translate(windowBox.left, windowBox.top);
    for (final area in markViews.expand((view) => view.getAllElements()).whereType<AreaElement>()) {
      final shape = area.shape;
      if (shape is! AreaShape) continue;
      final top = shape.upVertexs.single;
      final bottom = shape.downVertexs.single;
      final middle = <Offset>[];
      var peak = 0;
      var maxHeight = -1.0;
      for (var i = 0; i < top.length; i++) {
        middle.add((top[i] + bottom[i]) / 2);
        final height = bottom[i].dy - top[i].dy;
        if (height > maxHeight) {
          peak = i;
          maxHeight = height;
        }
      }
      final name = (area.elementList.first.datum.origin as _Population).state.name;
      _paintStateName(
        canvas.canvas,
        name,
        _basis(middle),
        (peak / (middle.length - 1)).clamp(0.05, 0.95),
      );
    }
    canvas.restore();
  }

  // 均匀三次 B 样条中线，仅用于州名排版，面积边界保持线性插值
  Path _basis(List<Offset> points) {
    final first = points.first;
    final next = points[1];
    final path = Path()
      ..moveTo(first.dx, first.dy)
      ..lineTo((5 * first.dx + next.dx) / 6, (5 * first.dy + next.dy) / 6);
    for (var i = 2; i <= points.length; i++) {
      final a = points[i - 2];
      final b = points[i - 1];
      final c = points[math.min(i, points.length - 1)];
      path.cubicTo(
        (2 * a.dx + b.dx) / 3,
        (2 * a.dy + b.dy) / 3,
        (a.dx + 2 * b.dx) / 3,
        (a.dy + 2 * b.dy) / 3,
        (a.dx + 4 * b.dx + c.dx) / 6,
        (a.dy + 4 * b.dy + c.dy) / 6,
      );
    }
    return path..lineTo(points.last.dx, points.last.dy);
  }

  void _paintStateName(Canvas canvas, String name, Path path, double labelOffset) {
    final metric = path.computeMetrics().first;
    final fullText = _populationText(name);
    var offset = metric.length * labelOffset - fullText.width / 2;
    fullText.dispose();
    for (final character in name.split('')) {
      final painter = _populationText(character);
      final position = offset + painter.width / 2;
      if (position >= 0 && position <= metric.length) {
        final tangent = metric.getTangentForOffset(position)!;
        canvas.save();
        canvas.translate(tangent.position.dx, tangent.position.dy);
        canvas.rotate(math.atan2(tangent.vector.dy, tangent.vector.dx));
        painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
        canvas.restore();
      }
      offset += painter.width;
      painter.dispose();
    }
  }
}

TextPainter _populationText(String text) => TextPainter(
  text: TextSpan(
    text: text,
    style: const TextStyle(color: Colors.black, fontSize: 10, fontFamily: 'NotoSansSC'),
  ),
  textDirection: TextDirection.ltr,
)..layout();

class _PopulationAxes extends CustomPainter {
  const _PopulationAxes();

  @override
  void paint(Canvas canvas, Size size) {
    _paintAxes(canvas);
    _paintLegend(canvas);
  }

  void _paintAxes(Canvas canvas) {
    final line = Paint()
      ..color = Colors.black
      ..strokeWidth = 1;
    canvas.drawLine(_plot.bottomLeft, _plot.bottomRight, line);
    for (var year = 1800; year <= 1980; year += 20) {
      final x = _plot.left + _daysSinceStart(year) / _lastDay * _plot.width;
      canvas.drawLine(Offset(x, _plot.bottom), Offset(x, _plot.bottom + 6), line);
      _paintText(canvas, '$year', Offset(x, _plot.bottom + 9), center: true);
    }
    for (var tick = 0; tick <= 10; tick++) {
      final y = _plot.bottom - tick / 10 * _plot.height;
      canvas.drawLine(Offset(_plot.left - 6, y), Offset(_plot.left, y), line);
      _paintText(canvas, '${tick * 10}%', Offset(_plot.left - 9, y), right: true);
    }
  }

  void _paintLegend(Canvas canvas) {
    for (var i = 0; i < censusDivisions.length; i++) {
      final x = _plot.left + (i ~/ 2) * 174;
      final y = 728.0 + (i % 2) * 24;
      canvas.drawRect(Rect.fromLTWH(x, y, 20, 20), Paint()..color = Palette.schemeCategory10[i]);
      _paintText(canvas, censusDivisions[i], Offset(x + 25, y + 10));
    }
  }

  void _paintText(
    Canvas canvas,
    String text,
    Offset position, {
    bool center = false,
    bool right = false,
  }) {
    final painter = _populationText(text);
    final dx = right ? -painter.width : (center ? -painter.width / 2 : 0.0);
    painter.paint(canvas, position + Offset(dx, center ? 0 : -painter.height / 2));
    painter.dispose();
  }

  @override
  bool shouldRepaint(covariant _PopulationAxes oldDelegate) => false;
}
