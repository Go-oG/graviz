import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:graviz/graviz.dart';

class RectShapeSpec extends ShapeSpec {
  final Corner? corner;

  const RectShapeSpec({this.corner}) : super('rect');

  const RectShapeSpec.radius(Corner this.corner) : super('rect');

  bool isZero(Radius r) {
    return r.x <= 0 && r.y <= 0;
  }

  @override
  FutureOr<Shape> build(MarkView<Mark<dynamic>> view, ShapeDesc desc) {
    final rect = desc.boundary.asRect;
    Corner? corner = this.corner;
    corner ??= desc.corner;

    if (corner == null || corner.isEmpty) {
      return RectShape.fromRect(rect);
    }

    return RectShape.fromRRect(corner.toRRect(rect));
  }
}

class RectShape extends BaseShape {
  RRect _rect;
  RRect get rect => _rect;

  RectShape({required double left, required double top, required double right, required double bottom, super.dash})
    : _rect = RRect.fromLTRBR(left, top, right, bottom, Radius.zero);

  RectShape.fromRect(Rect rect, {super.dash}) : _rect = RRect.fromRectAndRadius(rect, Radius.zero);

  RectShape.fromRRect(RRect rect, {super.dash}) : _rect = rect;

  /// 更新几何并使边界、路径缓存失效
  void updateGeometry(RRect rect) {
    if (_rect == rect) return;
    _rect = rect;
    rebuild();
  }

  double get left => rect.left;

  double get top => rect.top;

  double get right => rect.right;

  double get bottom => rect.bottom;

  @override
  Rect? morphBoundsTo(Shape end) =>
      end is RectShape && runtimeType == end.runtimeType ? rect.outerRect.expandToInclude(end.rect.outerRect) : null;

  @override
  bool hasSameMorphGeometry(Shape end) =>
      end is RectShape && runtimeType == end.runtimeType && rect == end.rect && listEquals(dash, end.dash);

  @override
  NativeShapeTween? prepareNativeTween(Shape end) =>
      runtimeType == RectShape && end.runtimeType == RectShape ? _RectTween(rect, (end as RectShape).rect) : null;

  @override
  Path? Function(double) prepareLerp(covariant RectShape end) {
    if (runtimeType != RectShape || end.runtimeType != RectShape) {
      return super.prepareLerp(end);
    }
    final path = Path();
    return (t) => _lerpPath(end, t, path);
  }

  @override
  Path? lerp(covariant RectShape end, double t) {
    return _lerpPath(end, t, Path());
  }

  Path? _lerpPath(RectShape end, double t, Path path) {
    final next = RRect.lerp(rect, end.rect, t);
    if (next == null) {
      return null;
    }
    path.reset();
    return path..addRRect(next);
  }

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) => rect.contains(point);

  @override
  Boundary onBoundary() => RectBoundary.fromRect(rect.outerRect);

  @override
  List<Curve?> onBuildSegments() => CurveUtil.ofRRect(rect);

  @override
  bool get isClosedShape => true;

  @override
  bool get isSimpleShape => true;

  @override
  void onDrawArea(Canvas2 canvas, Paint paint) => canvas.drawRRect(rect, paint);

  @override
  void onDrawStroke(Canvas2 canvas, Paint paint) => canvas.drawRRect(rect, paint);
}

class _RectTween extends NativeShapeTween {
  final RRect begin;
  final RRect end;
  RRect value;

  _RectTween(this.begin, this.end) : value = begin;

  @override
  void update(double t) => value = RRect.lerp(begin, end, t)!;

  @override
  void draw(Canvas2 canvas, Paint paint) => canvas.drawRRect(value, paint);

  @override
  Rect get currentBounds => value.outerRect;
}
