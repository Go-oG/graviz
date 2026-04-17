import 'dart:async';

import 'package:graviz/graviz.dart';

final class LinkLayoutAttr extends LayoutAttr {
  Normalized? startX;
  Normalized? startY;
  Normalized? endX;
  Normalized? endY;
  bool arrow;
  Num arrowSize;
  double cornerRatio;

  LinkLayoutAttr({this.arrow = false, this.arrowSize = const Num.percent(0.4), this.cornerRatio = 0.333});

  bool get hasPosition => startX != null && startY != null && endX != null && endY != null;

  @override
  FutureOr<Shape> toShape(
    MarkView view,
    MarkElement element,
    ShapeSpec shapeType,
    LineStyle lineStyle,
    List<double> dash,
  ) {
    final sx = startX;
    final sy = startY;
    final ex = endX;
    final ey = endY;
    if (sx == null || sy == null || ex == null || ey == null) {
      return EmptyShape();
    }
    final xBinding = view.xBinding;
    final yBinding = view.yBinding;
    if (xBinding == null || yBinding == null) {
      return EmptyShape();
    }

    return LinkShape(
      start: view.coord.pixelPosOf(xBinding, sx, yBinding, sy),
      end: view.coord.pixelPosOf(xBinding, ex, yBinding, ey),
      shapeType: LinkShapeType.parse(shapeType),
      polarCenter: view.coord is PolarCoordView ? (view.coord as PolarCoordView).coordCenter : null,
      arrow: arrow,
      arrowSize: arrowSize,
      cornerRatio: cornerRatio,
      dash: dash,
    );
  }
}
