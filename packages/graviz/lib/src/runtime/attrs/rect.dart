import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:graviz/graviz.dart';

class RectLayoutAttr extends LayoutAttr {
  double value = 0;
  double left = 0;
  double top = 0;
  double right = 0;
  double bottom = 0;

  RectLayoutAttr();

  RectLayoutAttr.fromRect(Rect rect) {
    left = rect.left;
    top = rect.top;
    right = rect.right;
    bottom = rect.bottom;
  }

  RectLayoutAttr.fromCircle(Offset center, double radius) {
    left = center.dx - radius;
    top = center.dy - radius;
    right = center.dx + radius;
    bottom = center.dy + radius;
  }

  double get minSide => min(width, height);

  double get maxSide => max(width, height);

  double get width => (right - left);

  double get height => bottom - top;

  Offset get center => Offset((left + right) / 2, (top + bottom) / 2);

  Size get size => Size(width, height);

  @override
  RectBoundary createBoundary(MarkView view) {
    return offsetBoundary(RectBoundary.fromLTWH(left, top, width, height)) as RectBoundary;
  }

  @override
  FutureOr<Shape> toShape(view, element, ShapeSpec shapeType, LineStyle lineStyle, dash) {
    final boundary = createBoundary(view);
    final created = chartFactory.createShape(
      view,
      shapeType,
      ShapeDesc(element: element, boundary: boundary, dash: dash, lineStyle: lineStyle),
    );
    if (created is Future<Shape?>) {
      return created.then(
        (shape) =>
            shape ??
            RectShape(
              left: boundary.left,
              top: boundary.top,
              right: boundary.right,
              bottom: boundary.bottom,
              dash: dash,
            ),
      );
    }
    return created ??
        RectShape(
          left: boundary.left,
          top: boundary.top,
          right: boundary.right,
          bottom: boundary.bottom,
          dash: dash,
        );
  }
}

class Rect2LayoutAttr extends OffsetLayoutAttr {
  ///配置兜底Shape是否使用Circle
  final bool shapeUseCircle;

  double value = 0;

  double width;

  double height;

  Rect2LayoutAttr({required this.width, required this.height, this.shapeUseCircle = true});

  factory Rect2LayoutAttr.fromSize({required Size size, bool shapeUseCircle = true}) {
    return Rect2LayoutAttr(width: size.width, height: size.height, shapeUseCircle: shapeUseCircle);
  }

  void fill(Rect rect) {
    width = rect.width;
    height = rect.height;
    x = rect.centerX;
    y = rect.centerY;
  }

  Size get size => Size(width, height);

  double get left => x - width / 2;

  double get top => y - height / 2;

  double get right => x + width / 2;

  double get bottom => y + height / 2;

  double get maxSide => max(width, height);

  double get minSide => min(width, height);

  double get r => minSide / 2;

  @override
  RectBoundary createBoundary(MarkView view) {
    return offsetBoundary(
          RectBoundary.fromCenter(center: view.convert(normalizedX, normalizedY), width: width, height: height),
        )
        as RectBoundary;
  }

  @override
  bool updateShapePosition(MarkView view, MarkElement element) {
    final shape = element.shape;
    final spec = element.generateShapeType();
    final boundary = createBoundary(view);
    if (shape.runtimeType == CircleShape && spec.runtimeType == CircleShapeSpec) {
      (shape as CircleShape).updateGeometry(boundary.boxCenter, boundary.size.shortestSide / 2);
      return true;
    }
    if (shape.runtimeType == RectShape && spec.runtimeType == RectShapeSpec) {
      final corner = (spec as RectShapeSpec).corner;
      (shape as RectShape).updateGeometry(
        corner == null ? RRect.fromRectAndRadius(boundary.asRect, Radius.zero) : corner.toRRect(boundary.asRect),
      );
      return true;
    }
    return false;
  }

  @override
  FutureOr<Shape> toShape(
    MarkView view,
    MarkElement element,
    ShapeSpec shapeType,
    LineStyle lineStyle,
    List<double> dash,
  ) {
    final boundary = createBoundary(view);
    final created = chartFactory.createShape(
      view,
      shapeType,
      ShapeDesc(element: element, boundary: boundary, dash: dash, lineStyle: lineStyle),
    );
    Shape fallback() => !shapeUseCircle
        ? RectShape(
            left: boundary.left,
            top: boundary.top,
            right: boundary.right,
            bottom: boundary.bottom,
            dash: dash,
          )
        : CircleShape(center: boundary.center, radius: min(width, height) / 2, dash: dash);
    if (created is Future<Shape?>) {
      return created.then((shape) => shape ?? fallback());
    }
    return created ?? fallback();
  }
}
