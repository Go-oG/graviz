import 'dart:math' as math;

import '../../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Animation, Curve, Element;
import 'package:flutter/scheduler.dart';
import 'package:graviz/graviz.dart' hide Align;

import '../../source_code.g.dart';

// 迁移自 Mike Bostock 的 https://observablehq.com/@d3/epicyclic-gearing
final epicyclicGearingExample = ExampleItem.of(
  '行星齿轮传动',
  'assets/previews/creative/charts/epicyclic_gearing.png',
  sourceCode: exampleSources['creative/charts/epicyclic_gearing.dart']!,
  builder: (_) => const _EpicyclicGearing(),
);

enum _FixedGear {
  annulus('齿圈（annulus）', 0.5),
  planets('行星架（planets）', double.infinity),
  sun('太阳轮（sun）', -0.1);

  final String label;
  final double frameRadius;

  const _FixedGear(this.label, this.frameRadius);
}

class _GearMotion {
  double angle = 0;
  double frameAngle = 0;

  void reset() {
    angle = 0;
    frameAngle = 0;
  }

  void advance(double seconds, _FixedGear fixed) {
    // 原例每帧推进 0.08 度，以 60 帧为基准换算时间，保持不同刷新率下转速一致
    final delta = seconds * 60 * 0.08;
    angle = (angle + delta) % 360;
    frameAngle = (frameAngle + delta / fixed.frameRadius) % 360;
  }
}

class _EpicyclicGearing extends StatefulWidget {
  const _EpicyclicGearing();

  @override
  State<_EpicyclicGearing> createState() => _EpicyclicGearingState();
}

class _EpicyclicGearingState extends State<_EpicyclicGearing> with SingleTickerProviderStateMixin {
  final _motion = _GearMotion();
  final _controller = ChartController();
  late final Ticker _ticker;
  late final Widget _chart;
  Duration? _previous;
  _FixedGear _fixed = _FixedGear.planets;
  bool _playing = true;

  @override
  void initState() {
    super.initState();
    _chart = Chart(
      ChartOption(
        marks: [
          PointMark<_GearMotion>(
            dataProvider: ConstDataProvider([_motion]),
            encoders: const [],
            layoutTransform: const _GearingLayout(),
            animation: AnimationSpec.none,
            tileCache: false,
          ),
        ],
        coord: [CustomCoord()],
        animation: AnimationSpec.none,
        advanceConfig: const EngineConfig(enableMarkTiling: false),
        legend: const Legend(show: false),
        toolTip: null,
        interactions: const [],
      ),
      controller: _controller,
    );
    _ticker = createTicker(_tick)..start();
  }

  void _tick(Duration elapsed) {
    final previous = _previous;
    _previous = elapsed;
    if (previous == null) return;
    _motion.advance((elapsed - previous).inMicroseconds / Duration.microsecondsPerSecond, _fixed);
    _repaint();
  }

  void _repaint() {
    final context = _controller.context;
    if (context == null) return;
    for (final view in context.viewManager.markViewMap.values) {
      view.repaint();
    }
  }

  void _reset() {
    _motion.reset();
    _previous = null;
    _repaint();
  }

  void _togglePlaying() {
    setState(() => _playing = !_playing);
    _previous = null;
    if (_playing) {
      _ticker.start();
    } else {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Wrap(
            spacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('固定部件'),
              DropdownButton<_FixedGear>(
                value: _fixed,
                items: [
                  for (final fixed in _FixedGear.values)
                    DropdownMenuItem(value: fixed, child: Text(fixed.label)),
                ],
                onChanged: (fixed) {
                  if (fixed == null || fixed == _fixed) return;
                  setState(() => _fixed = fixed);
                  _reset();
                },
              ),
              IconButton(
                tooltip: _playing ? '暂停' : '播放',
                onPressed: _togglePlaying,
                icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
              ),
              IconButton(tooltip: '重置', onPressed: _reset, icon: const Icon(Icons.restart_alt)),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final side = math.min(640.0, math.min(constraints.maxWidth, constraints.maxHeight));
              return Center(
                child: SizedBox.square(dimension: side, child: _chart),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Gear {
  final double radius;
  final Offset origin;
  final Color color;
  final Path path;

  _Gear(int teeth, this.radius, this.origin, this.color, {bool annulus = false})
    : path = _gearPath(teeth, radius, annulus: annulus);
}

final _gears = [
  _Gear(80, -0.5, Offset.zero, const Color(0xFFC6DBEF), annulus: true),
  _Gear(16, 0.1, Offset.zero, const Color(0xFF6BAED6)),
  _Gear(32, -0.2, const Offset(0, -0.3), const Color(0xFF9ECAE1)),
  _Gear(
    32,
    -0.2,
    Offset(-0.3 * math.sin(2 * math.pi / 3), -0.3 * math.cos(2 * math.pi / 3)),
    const Color(0xFF9ECAE1),
  ),
  _Gear(
    32,
    -0.2,
    Offset(0.3 * math.sin(2 * math.pi / 3), -0.3 * math.cos(2 * math.pi / 3)),
    const Color(0xFF9ECAE1),
  ),
];

Path _gearPath(int teeth, double radius, {bool annulus = false}) {
  const toothRadius = 0.008;
  final r2 = radius.abs();
  var r0 = r2 - toothRadius;
  var r1 = r2 + toothRadius;
  var r3 = 0.02;
  if (annulus) {
    r3 = r0;
    r0 = r1;
    r1 = r3;
    r3 = r2 + toothRadius * 3;
  }
  final da = math.pi / teeth;
  var angle = -math.pi / 2 + (annulus ? math.pi / teeth : 0);
  Offset point(double r) => Offset(r * math.cos(angle), r * math.sin(angle));
  final start = point(r0);
  final path = Path()..moveTo(start.dx, start.dy);
  void line(double r) {
    final p = point(r);
    path.lineTo(p.dx, p.dy);
  }

  for (var i = 0; i < teeth; i++) {
    angle += da;
    path.arcToPoint(point(r0), radius: Radius.circular(r0));
    line(r2);
    angle += da / 3;
    line(r1);
    angle += da / 3;
    path.arcToPoint(point(r1), radius: Radius.circular(r1));
    angle += da / 3;
    line(r2);
    line(r0);
  }
  path.close();
  // 孔洞使用相反绕向，齿圈则以外圆包围内齿，保留原例的非零填充规则
  path
    ..moveTo(0, -r3)
    ..arcToPoint(Offset(0, r3), radius: Radius.circular(r3), clockwise: false)
    ..arcToPoint(Offset(0, -r3), radius: Radius.circular(r3), clockwise: false)
    ..close();
  return path;
}

class _GearingLayout extends StaticMarkLayout {
  const _GearingLayout();

  @override
  void layout(CoreMarkView view, List<MarkElement> elementList) {
    for (final element in elementList.whereType<LeafElement>()) {
      element.attr = _GearingAttr(view.size, element.datum.origin as _GearMotion);
    }
  }
}

class _GearingAttr extends LayoutAttr {
  final Size size;
  final _GearMotion motion;

  _GearingAttr(this.size, this.motion);

  @override
  Shape toShape(
    MarkView view,
    MarkElement element,
    ShapeSpec type,
    LineStyle lineStyle,
    List<double> dash,
  ) => _GearingShape(size, motion);
}

class _GearingShape extends Shape with ShapeMixin {
  final Size canvasSize;
  final _GearMotion motion;

  _GearingShape(this.canvasSize, this.motion);

  @override
  Boundary onBoundary() => RectBoundary.fromRect(Offset.zero & canvasSize);

  @override
  Path getPath() => Path()..addRect(Offset.zero & canvasSize);

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) => false;

  @override
  List<Curve> onBuildSegments() => const [];

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double animateT) {
    final scale = canvasSize.shortestSide / 1.06;
    final fill = Paint()..style = PaintingStyle.fill;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.black
      ..strokeWidth = 1 / 640;
    canvas.save();
    canvas.translate(canvasSize.width / 2, canvasSize.height / 2);
    canvas.scale(scale);
    canvas.rotate(motion.frameAngle * math.pi / 180);
    for (final gear in _gears) {
      canvas.save();
      canvas.translate(gear.origin.dx, gear.origin.dy);
      canvas.rotate((motion.angle / gear.radius % 360) * math.pi / 180);
      canvas.drawPath(gear.path, fill..color = gear.color);
      canvas.drawPath(gear.path, stroke);
      canvas.restore();
    }
    canvas.restore();
  }
}
