import 'dart:async';

import 'package:graviz/graviz.dart';

class PositiveLayoutAttr extends OffsetLayoutAttr {
  PositiveLayoutAttr();

  int sideCount = 0;
  double r = 0;
  Angle angleOffset = Angle.zero;

  @override
  RectBoundary createBoundary(MarkView view) {
    return offsetBoundary(RectBoundary.fromCircle(center: view.convert(normalizedX, normalizedY), radius: r))
        as RectBoundary;
  }

  @override
  FutureOr<Shape> toShape(MarkView view, MarkElement element, ShapeSpec shapeType, LineStyle lineStyle, dash) {
    final boundary = createBoundary(view);
    return PositiveShape(center: boundary.center, sideCount: sideCount, radius: r, dash: dash, rotate: angleOffset);
  }
}
