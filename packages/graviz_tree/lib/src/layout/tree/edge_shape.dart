import 'dart:ui';

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

class TreeEdgeLayoutAttr extends LineLayoutAttr {
  final LineStyle treeLineStyle;

  TreeEdgeLayoutAttr({required this.treeLineStyle});

  @override
  Shape toShape(view, element, shapeType, lineStyle, List<double> dash) {
    final start = Offset(startX, startY);
    final end = Offset(endX, endY);
    if (!_isValidPoint(start) || !_isValidPoint(end)) {
      return EmptyShape();
    }

    final curves = treeLineStyle.apply([start, end]);
    if (curves.isEmpty) {
      return EmptyShape();
    }
    return TreeEdgeShape(curves, dash: dash);
  }

  bool _isValidPoint(Offset point) => point.dx.isFinite && point.dy.isFinite;
}

class TreeEdgeShape extends BaseShape {
  final List<Curve> curves;

  TreeEdgeShape(this.curves, {super.dash});

  @override
  bool get isClosedShape => false;

  @override
  bool get isSimpleShape => false;

  @override
  List<Curve?> onBuildSegments() => curves;

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) {
    if (!boundary.contains(point, accuracy: accuracy)) {
      return false;
    }
    return curves.any((curve) => curve.contains(point, epsilon: accuracy));
  }

  @override
  void onDrawArea(Canvas2 canvas, Paint paint) {}

  @override
  void onDrawStroke(Canvas2 canvas, Paint paint) {}

  @override
  void rebuild() {
    clearSegment();
    super.rebuild();
  }
}
