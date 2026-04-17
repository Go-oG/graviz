import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:graviz/graviz.dart';

class CircleShapeSpec extends ShapeSpec {
  final Num ir;
  final Num or;

  const CircleShapeSpec({this.ir = Num.zero, this.or = Num.full}) : super('circle');

  @override
  FutureOr<Shape> build(MarkView<Mark<dynamic>> view, ShapeDesc desc) {
    final boundary = desc.boundary;
    final size = boundary.size.shortestSide;
    if (boundary is RectBoundary) {
      return CircleShape(center: boundary.boxCenter, radius: size / 2, dash: desc.dash);
    }
    if (boundary is PolarBoundary) {
      return CircleShape(center: boundary.center, radius: size / 2, dash: desc.dash);
    }

    throw UnimplementedError();
  }
}

class CircleShape extends BaseShape {
  Offset _center;
  double _radius;
  Offset get center => _center;
  double get radius => _radius;

  CircleShape({required Offset center, required double radius, super.dash}) : _center = center, _radius = radius;

  /// 更新几何并使边界、路径缓存失效
  void updateGeometry(Offset center, double radius) {
    if (_center == center && _radius == radius) return;
    _center = center;
    _radius = radius;
    rebuild();
  }

  @override
  Rect? morphBoundsTo(Shape end) => end is CircleShape && runtimeType == end.runtimeType
      ? boundary.asRect.expandToInclude(end.boundary.asRect)
      : null;

  @override
  bool hasSameMorphGeometry(Shape end) =>
      end is CircleShape &&
      runtimeType == end.runtimeType &&
      center == end.center &&
      radius == end.radius &&
      listEquals(dash, end.dash);

  @override
  NativeShapeTween? prepareNativeTween(Shape end) => runtimeType == CircleShape && end.runtimeType == CircleShape
      ? _CircleTween(center, radius, (end as CircleShape).center, end.radius)
      : null;

  @override
  Path? Function(double) prepareLerp(covariant CircleShape end) {
    if (runtimeType != CircleShape || end.runtimeType != CircleShape) {
      return super.prepareLerp(end);
    }
    final path = Path();
    return (t) => _lerpPath(end, t, path);
  }

  @override
  Path? lerp(covariant CircleShape end, double t) {
    return _lerpPath(end, t, Path());
  }

  Path _lerpPath(CircleShape end, double t, Path path) {
    path.reset();
    path.addOval(
      Rect.fromCircle(center: Offset.lerp(center, end.center, t)!, radius: lerpDouble(radius, end.radius, t)!),
    );
    return path;
  }

  @override
  Boundary onBoundary() => RectBoundary.fromCircle(center: center, radius: radius);

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) =>
      (point - center).distanceSquared <= radius * radius + accuracy;

  @override
  bool get isClosedShape => true;

  @override
  bool get isSimpleShape => true;

  @override
  List<Curve> onBuildSegments() => CurveUtil.ofCircle(center, radius);

  @override
  void onDrawStroke(Canvas2 canvas, Paint paint) {
    if (!center.isFinite || !radius.isFinite) {
      return;
    }
    canvas.drawCircle(center, radius, paint);
  }

  @override
  void onDrawArea(Canvas2 canvas, Paint paint) {
    if (!center.isFinite || !radius.isFinite) {
      return;
    }
    canvas.drawCircle(center, radius, paint);
  }
}

class _CircleTween extends NativeShapeTween {
  final Offset begin;
  final Offset end;
  final double beginRadius;
  final double endRadius;
  Offset center;
  double radius;

  _CircleTween(this.begin, this.beginRadius, this.end, this.endRadius) : center = begin, radius = beginRadius;

  @override
  void update(double t) {
    center = Offset.lerp(begin, end, t)!;
    radius = lerpDouble(beginRadius, endRadius, t)!;
  }

  @override
  void draw(Canvas2 canvas, Paint paint) => canvas.drawCircle(center, radius, paint);

  @override
  Rect get currentBounds => Rect.fromCircle(center: center, radius: radius.abs());
}
