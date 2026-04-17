import 'dart:async';
import 'dart:ui';

import 'package:graviz/graviz.dart';

class CircleLayoutAttr extends OffsetLayoutAttr {
  CircleLayoutAttr();

  Size size = Size.zero;

  double get r => size.shortestSide / 2;

  set r(double v) => size = Size.square(v * 2);

  double get angle => x;

  set angle(double v) => x = v;

  @override
  RectBoundary createBoundary(MarkView view) {
    return offsetBoundary(
          RectBoundary.fromCenter(
            center: view.convert(normalizedX, normalizedY),
            width: size.width,
            height: size.height,
          ),
        )
        as RectBoundary;
  }

  @override
  FutureOr<Shape> toShape(view, element, shapeType, lineStyle, dash) {
    final boundary = createBoundary(view);
    final created = chartFactory.createShape(
      view,
      shapeType,
      ShapeDesc(
        element: element,
        boundary: boundary,
        dash: dash,
        lineStyle: lineStyle,
      ),
    );
    if (created is Future<Shape?>) {
      return created.then((shape) => shape ?? CircleShape(center: boundary.center, radius: r, dash: dash));
    }
    return created ?? CircleShape(center: boundary.center, radius: r, dash: dash);
  }
}
