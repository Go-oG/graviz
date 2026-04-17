import 'dart:math';
import 'dart:ui';

import 'package:dart_graph/dart_graph.dart' as dg;
import 'package:graviz/graviz.dart';

enum LinkShapeType {
  link,
  arc,
  smooth,
  vhv;

  static LinkShapeType parse(ShapeSpec? type) {
    return switch (type?.name) {
      'arc' => LinkShapeType.arc,
      'smooth' => LinkShapeType.smooth,
      'vhv' => LinkShapeType.vhv,
      _ => LinkShapeType.link,
    };
  }
}

final class LinkShape extends Shape with ShapeMixin {
  final Offset start;
  final Offset end;
  final Offset? polarCenter;
  final LinkShapeType shapeType;
  final bool arrow;
  final Num arrowSize;
  final double cornerRatio;

  late final _LinkPathData _pathData = _buildPathData();
  Path? _dashPath;

  LinkShape({
    required this.start,
    required this.end,
    required this.shapeType,
    this.polarCenter,
    this.arrow = false,
    this.arrowSize = const Num.percent(0.4),
    this.cornerRatio = 1 / 3,
    super.dash,
  });

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) {
    if (!boundary.contains(point, accuracy: accuracy)) {
      return false;
    }
    if (_pathData.path.contains(point)) {
      return true;
    }
    for (final segment in segments) {
      if (segment == null) {
        continue;
      }

      if (segment.contains(point, epsilon: accuracy)) {
        return true;
      }
    }
    return false;
  }

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double animateT) {
    if (!style.canDrawStroke) {
      return;
    }
    final path = _pathData.path;
    final paint = getStrokePaint(style);
    if (dash.isEmpty) {
      canvas.drawPath(path, paint);
      return;
    }
    final dashed = _dashPath ??= path.dashPath(dash);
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
  Boundary onBoundary() => RectBoundary.fromRect(_pathData.path.getBounds());

  @override
  List<Curve?> onBuildSegments() => _pathData.curves;

  @override
  Path? getPath() => _pathData.path;

  @override
  Path? Function(double) prepareLerp(covariant LinkShape end) {
    final morph = preparePathMorph(end);
    return (t) => morph?.lerp(t);
  }

  _LinkPathData _buildPathData() {
    final path = Path()..moveTo2(start);
    final curves = <Curve>[];

    switch (shapeType) {
      case LinkShapeType.link:
        path.lineTo2(end);
        curves.add(CurveUtil.ofLine(start, end));

      case LinkShapeType.arc:
        _appendArc(path, curves);

      case LinkShapeType.smooth:
        final centerX = (start.dx + end.dx) / 2;
        final c1 = Offset(centerX, start.dy);
        final c2 = Offset(centerX, end.dy);
        path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, end.dx, end.dy);
        curves.add(Curve(start: start, c1: c1, c2: c2, end: end));

      case LinkShapeType.vhv:
        if (polarCenter != null) {
          _appendPolarVhv(path, curves, polarCenter!);
        } else {
          final ratio = cornerRatio.clamp(0.0, 1.0);
          final midY = start.dy + (end.dy - start.dy) * ratio;
          final p1 = Offset(start.dx, midY);
          final p2 = Offset(end.dx, midY);
          path.lineTo2(p1);
          path.lineTo2(p2);
          path.lineTo2(end);
          curves.add(CurveUtil.ofLine(start, p1));
          curves.add(CurveUtil.ofLine(p1, p2));
          curves.add(CurveUtil.ofLine(p2, end));
        }
    }

    if (arrow) {
      _appendArrow(path, curves);
    }
    return _LinkPathData(path, curves);
  }

  void _appendArc(Path path, List<Curve> curves) {
    final center = polarCenter;
    if (center != null) {
      final c1 = center;
      path.quadraticBezierTo(c1.dx, c1.dy, end.dx, end.dy);
      final q1 = start + (c1 - start) * (2 / 3);
      final q2 = end + (c1 - end) * (2 / 3);
      curves.add(Curve(start: start, c1: q1, c2: q2, end: end));
      return;
    }

    final arcCenter = (start + end) / 2;
    final radius = (end - start).distance / 2;
    if (radius <= kAccuracy) {
      path.lineTo2(end);
      curves.add(CurveUtil.ofLine(start, end));
      return;
    }

    final startAngle = _angle(arcCenter - start) + pi;
    final endAngle = _angle(arcCenter - end) + pi;
    final sweep = endAngle - startAngle;
    path.arcTo(Rect.fromCircle(center: arcCenter, radius: radius), startAngle, sweep, false);
    curves.addAll(dg.CurveUtil.fromArc(arcCenter, radius, startAngle.asRadians, sweep.asRadians));
  }

  void _appendPolarVhv(Path path, List<Curve> curves, Offset center) {
    final a = (start - center).distance;
    final b = (end - center).distance;
    final radius = a + (b - a) * cornerRatio.clamp(0.0, 1.0);
    if (radius <= kAccuracy) {
      path.lineTo2(end);
      curves.add(CurveUtil.ofLine(start, end));
      return;
    }

    final startAngle = _angle(center - start) + pi;
    final endAngle = _angle(center - end) + pi;
    final sweep = endAngle - startAngle;
    final arcStart = _pointOnCircle(center, radius, startAngle);
    if ((arcStart - start).distance > kAccuracy) {
      curves.add(CurveUtil.ofLine(start, arcStart));
    }
    path.arcTo(Rect.fromCircle(center: center, radius: radius), startAngle, sweep, false);
    path.lineTo2(end);
    curves.addAll(dg.CurveUtil.fromArc(center, radius, startAngle.asRadians, sweep.asRadians));
    curves.add(CurveUtil.ofLine(_pointOnCircle(center, radius, endAngle), end));
  }

  void _appendArrow(Path path, List<Curve> curves) {
    final vector = end - start;
    final distance = vector.distance;
    if (distance <= kAccuracy) {
      return;
    }

    final size = arrowSize.resolve(distance).clamp(0.0, distance);
    if (size <= kAccuracy) {
      return;
    }

    final angle = atan2(vector.dy, vector.dx);
    final arrowAngle1 = pi / 2 - angle - pi / 6;
    final arrow1 = Offset(end.dx - size * sin(arrowAngle1), end.dy - size * cos(arrowAngle1));
    final arrowAngle2 = angle - pi / 6;
    final arrow2 = Offset(end.dx - size * cos(arrowAngle2), end.dy - size * sin(arrowAngle2));

    path.moveTo2(arrow1);
    path.lineTo2(end);
    path.lineTo2(arrow2);
    curves.add(CurveUtil.ofLine(arrow1, end));
    curves.add(CurveUtil.ofLine(end, arrow2));
  }

  double _angle(Offset v) => atan2(v.dy, v.dx);

  Offset _pointOnCircle(Offset center, double radius, double angle) {
    return Offset(center.dx + cos(angle) * radius, center.dy + sin(angle) * radius);
  }
}

final class _LinkPathData {
  final Path path;
  final List<Curve> curves;

  const _LinkPathData(this.path, this.curves);
}
