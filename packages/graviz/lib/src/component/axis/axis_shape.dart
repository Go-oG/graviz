import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

typedef AxisSplitLineShape = AxisShape<ScaleData>;

typedef AxisSplitAreaShape = AxisShape<ScaleBand>;

abstract class AxisShape<T> extends Shape {
  final T value;

  PaintStyle style = PaintStyle.empty;

  AxisShape({required this.value, PaintStyle? style}) {
    if (style != null) {
      this.style = style;
    }
  }

  @nonVirtual
  @override
  bool contains(Offset point, {double accuracy = 1e-9}) => false;

  @nonVirtual
  @override
  List<Curve?> get segments => const [];

  @nonVirtual
  @override
  void rebuild() {
    super.rebuild();
  }

  @nonVirtual
  @override
  Boundary get boundary => Boundary.zero;

  @nonVirtual
  @override
  Size get size => Size.zero;
}

class PathAxisShape<T> extends AxisShape<T> {
  final Path shapePath;
  final bool useStroke;


  PathAxisShape({required this.shapePath, required this.useStroke, required super.value});

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, _) {
    canvas.drawPath(shapePath, style.asPaint(useStroke));
  }
}

class RectAxisShape<T> extends AxisShape<T> {
  final Rect rect;

  RectAxisShape({required this.rect, required super.value});

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, _) {
    canvas.drawRect(rect, style.asPaint(false));
  }
}

class ArcAxisShape<T> extends AxisShape<T> {
  final Arc arc;

  ArcAxisShape({required this.arc, required super.value});

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, _) {
    canvas.drawPath(arc.path, style.asPaint(false));
  }
}

class LineAxisShape<T> extends AxisShape<T> {
  final Offset start;
  final Offset end;
  @override
  final List<double> dash;

  Shape? _dashShape;

  LineAxisShape({
    required super.value,
    required this.start,
    required this.end,
    super.style,
    this.dash = const [],
  }) {
    if (dash.isNotEmpty) {
      _dashShape = PathsShape.fromVertex([start, end], dash: dash);
    }
  }

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, _) {
    final dashShape = _dashShape;
    if (dashShape != null) {
      dashShape.draw(canvas, viewport, style);
      return;
    }
    canvas.drawLine(start, end, style.asPaint(true));
  }

  @override
  void dispose() {
    _dashShape?.dispose();
    _dashShape = null;
    super.dispose();
  }
}

class CurveAxisShape<T> extends AxisShape<T> {
  final Offset center;
  final double radius;
  final Angle startAngle;
  final Angle sweepAngle;
  final double strokeWidth;
  @override
  final List<double> dash;
  late final Rect rect;
  Path? _dashPath;

  CurveAxisShape({
    required this.center,
    required this.radius,
    required this.startAngle,
    required this.sweepAngle,
    required super.value,
    required this.dash,
    this.strokeWidth = -1,
  }) {
    rect = Rect.fromCircle(center: center, radius: radius);
  }

  Path _resolveDashPath() {
    final cached = _dashPath;
    if (cached != null) return cached;
    final path = Path()..addArc(rect, startAngle.radians, sweepAngle.radians);
    return _dashPath = path.dashPath(dash);
  }

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, _) {
    final paint = strokeWidth > 0 ? style.asPaint(true, strokeWidth: strokeWidth) : style.asPaint(true);
    if (dash.isNotEmpty) {
      canvas.drawPath(_resolveDashPath(), paint);
      return;
    }
    canvas.drawArc2(rect, startAngle, sweepAngle, false, paint);
  }

  @override
  void dispose() {
    _dashPath = null;
    super.dispose();
  }
}
