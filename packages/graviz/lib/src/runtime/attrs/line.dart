import 'dart:async';

import 'package:graviz/graviz.dart';

class LineLayoutAttr extends LayoutAttr {
  LineLayoutAttr();

  Normalized startX = const Normalized(0);
  Normalized startY = const Normalized(0);

  Normalized endX = const Normalized(0);
  Normalized endY = const Normalized(0);

  @override
  FutureOr<Shape> toShape(MarkView view, MarkElement element, shapeType, lineStyle, List<double> dash) {
    final xBinding = view.xBinding;
    final yBinding = view.yBinding;
    if (xBinding == null || yBinding == null) {
      logW("无法获取坐标维度Encoder xEncoder:$xBinding yEncoder:$yBinding");
      return EmptyShape();
    }

    return LineShape(
      view.coord.pixelPosOf(xBinding, startX, yBinding, startY),
      view.coord.pixelPosOf(xBinding, endX, yBinding, endY),
      dash: dash,
    );
  }
}
