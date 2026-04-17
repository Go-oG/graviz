import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

class PolyLayoutAttr extends LayoutAttr {
  PolyLayoutAttr();

  List<Normalized> xList = [];
  List<Normalized> yList = [];

  @override
  FutureOr<Shape> toShape(view, MarkElement element, shapeType, LineStyle lineStyle, dash) {
    final coord = view.coord;
    if (xList.isEmpty || yList.isEmpty) {
      return EmptyShape();
    }
    final xBinding = view.xBinding;
    final yBinding = view.yBinding;
    if (xBinding == null || yBinding == null) {
      return EmptyShape();
    }

    final logicalX = xList.map((e) => coord.pixelOf(xBinding, e)).toList();
    final logicalY = yList.map((e) => coord.pixelOf(yBinding, e)).toList();
    Path path = Path();
    bool hasMove = false;

    if (coord is RadarCoordView) {
      final count = math.min(xList.length, yList.length);
      if (count < 3) {
        return EmptyShape();
      }
      for (var i = 0; i < count; i++) {
        final point = coord.pixelPosOf(xBinding, xList[i], yBinding, yList[i]);
        if (!hasMove) {
          hasMove = true;
          path.moveTo2(point);
          continue;
        }
        path.lineTo2(point);
      }
      path.close();
      return PathShape(path, true);
    }

    if (coord is! PolarCoordView) {
      final xTemp = coord.visualAxisOfBinding(xBinding).isX ? logicalX : logicalY;
      final yTemp = coord.visualAxisOfBinding(yBinding) == AxisDim.y ? logicalY : logicalX;
      xTemp.sort();
      yTemp.sort();
      for (var x in xTemp) {
        if (!hasMove) {
          hasMove = true;
          path.moveTo(x, yTemp.first);
          continue;
        }
        path.lineTo(x, yTemp.first);
      }

      for (var y in yTemp) {
        path.lineTo(xTemp.last, y);
      }

      for (var x in xTemp.reversed) {
        path.lineTo(x, yTemp.last);
      }

      for (var y in yTemp.reversed) {
        path.lineTo(xTemp.first, y);
      }
      path.close();
      return PathShape(path, true);
    }

    final xTemp = (coord.visualAxisOfBinding(xBinding) == AxisDim.angle ? logicalX : logicalY)..sort();
    final yTemp = coord.visualAxisOfBinding(yBinding) == AxisDim.radius ? logicalY : logicalX;
    final center = coord.coordCenter;
    yTemp.sort((a, b) => b.compareTo(a));
    for (var x in xTemp) {
      if (!hasMove) {
        hasMove = true;
        path.moveTo2(CoordUtil.circlePoint(yTemp.first, x.asRadians, center: center));
        continue;
      }
      path.arcToPoint(
        CoordUtil.circlePoint(yTemp.first, x.asRadians, center: center),
        radius: Radius.circular(yTemp.first),
      );
    }

    for (var y in yTemp) {
      path.lineTo2(CoordUtil.circlePoint(y, xTemp.last.asRadians, center: center));
    }
    for (var x in xTemp.reversed) {
      path.arcToPoint(
        CoordUtil.circlePoint(yTemp.last, x.asRadians, center: center),
        radius: Radius.circular(yTemp.last),
        clockwise: false,
      );
    }
    for (var y in yTemp.reversed) {
      path.lineTo2(CoordUtil.circlePoint(y, xTemp.first.asRadians, center: center));
    }
    path.close();
    return PathShape(path, true);
  }
}
