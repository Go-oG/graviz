import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:graviz/graviz.dart';

class VectorShapeType extends ShapeSpec {
  final bool arrow;
  final Num arrowSize;

  const VectorShapeType({this.arrow = true, this.arrowSize = const Num.percent(0.4)}) : super('vector');

  @override
  FutureOr<Shape> build(MarkView<Mark<dynamic>> view, ShapeDesc desc) {
    return VectorShape(start: Offset.zero, end: Offset.zero, arrow: arrow, arrowSize: arrowSize, dash: desc.dash);
  }
}

class VectorShape extends Shape with ShapeMixin {
  final Offset start;
  final Offset end;
  final bool arrow;
  final Num arrowSize;

  late final Path _path = _buildPath();
  Path? _dashPath;

  VectorShape({
    required this.start,
    required this.end,
    this.arrow = true,
    this.arrowSize = const Num.percent(0.4),
    super.dash,
  });

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) {
    if (!boundary.contains(point, accuracy: accuracy)) {
      return false;
    }
    return SegmentLine(start, end).containsPoint(point, epsilon: accuracy) || _path.contains(point);
  }

  @override
  Path? getPath() => _path;

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double animateT) {
    if (!style.canDrawStroke) {
      return;
    }
    final paint = getStrokePaint(style);
    if (dash.isEmpty) {
      canvas.drawPath(_path, paint);
      return;
    }
    final dashed = _dashPath ??= _path.dashPath(dash);
    canvas.drawPath(dashed, paint);
  }

  @override
  void onDashChanged() {
    _dashPath = null;
    super.onDashChanged();
  }

  @override
  void rebuild() {
    _dashPath = null;
    super.rebuild();
  }

  @override
  Boundary onBoundary() => RectBoundary.fromRect(_path.getBounds());

  @override
  List<Curve?> onBuildSegments() => [CurveUtil.ofLine(start, end)];

  @override
  Path? Function(double) prepareLerp(covariant VectorShape end) {
    final morph = preparePathMorph(end);
    return (t) => morph?.lerp(t);
  }

  Path _buildPath() {
    final path = Path()
      ..moveTo2(start)
      ..lineTo2(end);
    if (!arrow) {
      return path;
    }

    final vector = end - start;
    final distance = vector.distance;
    if (distance <= kAccuracy) {
      return path;
    }
    final size = arrowSize.resolve(distance).clamp(0.0, distance);
    if (size <= kAccuracy) {
      return path;
    }

    final angle = atan2(vector.dy, vector.dx);
    final arrowAngle1 = pi / 2 - angle - pi / 6;
    final arrow1 = Offset(end.dx - size * sin(arrowAngle1), end.dy - size * cos(arrowAngle1));
    final arrowAngle2 = angle - pi / 6;
    final arrow2 = Offset(end.dx - size * cos(arrowAngle2), end.dy - size * sin(arrowAngle2));
    path
      ..moveTo2(arrow1)
      ..lineTo2(end)
      ..lineTo2(arrow2);
    return path;
  }
}
