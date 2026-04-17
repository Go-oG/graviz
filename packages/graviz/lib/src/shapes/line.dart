import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

class LineShape extends BaseShape {
  Offset _start;
  Offset _end;
  Offset get start => _start;
  Offset get end => _end;
  List<Curve>? _curves;
  SegmentLine? _segment;
  List<Curve> get curves => _curves ??= [CurveUtil.ofLine(start, end)];
  SegmentLine get _hitLine => _segment ??= SegmentLine(start, end);

  LineShape(Offset start, Offset end, {super.dash}) : _start = start, _end = end;

  /// 更新端点并使边界、路径缓存失效
  void updateGeometry(Offset start, Offset end) {
    if (_start == start && _end == end) return;
    _start = start;
    _end = end;
    _curves = null;
    _segment = null;
    rebuild();
  }

  @override
  Rect? morphBoundsTo(Shape end) =>
      end is LineShape && runtimeType == end.runtimeType ? boundary.asRect.expandToInclude(end.boundary.asRect) : null;

  @override
  bool hasSameMorphGeometry(Shape end) =>
      end is LineShape &&
      runtimeType == end.runtimeType &&
      start == end.start &&
      this.end == end.end &&
      listEquals(dash, end.dash);

  @override
  NativeShapeTween? prepareNativeTween(Shape end) => runtimeType == LineShape && end.runtimeType == LineShape
      ? _LineTween(start, this.end, (end as LineShape).start, end.end)
      : null;

  @override
  Path? Function(double) prepareLerp(covariant LineShape end) {
    if (runtimeType != LineShape || end.runtimeType != LineShape) {
      return super.prepareLerp(end);
    }
    final path = Path();
    return (t) => _lerpPath(end, t, path);
  }

  @override
  Path? lerp(covariant LineShape end, double t) {
    return _lerpPath(end, t, Path());
  }

  Path _lerpPath(LineShape end, double t, Path path) {
    path.reset();
    path.moveTo(lerpDouble(start.dx, end.start.dx, t)!, lerpDouble(start.dy, end.start.dy, t)!);
    path.lineTo(lerpDouble(this.end.dx, end.end.dx, t)!, lerpDouble(this.end.dy, end.end.dy, t)!);
    return path;
  }

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) => _hitLine.containsPoint(point, epsilon: accuracy);

  @override
  Boundary onBoundary() => RectBoundary.fromRect(Rect.fromPoints(start, end));

  @override
  bool get isClosedShape => false;

  @override
  bool get isSimpleShape => true;

  @override
  List<Curve?> onBuildSegments() => curves;

  @override
  void onDrawArea(Canvas2 canvas, Paint paint) {}

  @override
  void onDrawStroke(Canvas2 canvas, Paint paint) {
    canvas.drawLine(start, end, paint);
  }
}

class _LineTween extends NativeShapeTween {
  final Offset beginStart;
  final Offset beginEnd;
  final Offset endStart;
  final Offset endEnd;
  Offset start;
  Offset end;

  _LineTween(this.beginStart, this.beginEnd, this.endStart, this.endEnd) : start = beginStart, end = beginEnd;

  @override
  void update(double t) {
    start = Offset.lerp(beginStart, endStart, t)!;
    end = Offset.lerp(beginEnd, endEnd, t)!;
  }

  @override
  void draw(Canvas2 canvas, Paint paint) => canvas.drawLine(start, end, paint);

  @override
  Rect get currentBounds => Rect.fromPoints(start, end);
}
