import 'package:dart_graph/dart_graph.dart';
import 'package:flutter/painting.dart';

Rect alignToRect(Offset offset, Alignment align, double width, double height) {
  final dx = offset.dx - (align.x + 1) / 2 * width;
  final dy = offset.dy - (align.y + 1) / 2 * height;
  return Rect.fromLTWH(dx, dy, width, height);
}

extension AngleAlignExt on Angle {
  ///给定角度值返回其文本绘制对齐模式
  Alignment asAlignment({bool inner = false}) {
    Offset offset = CoordUtil.circlePoint(1, this, center: Offset.zero);
    if (!inner) {
      return Alignment(-offset.dx, -offset.dy);
    }
    return Alignment(offset.dx, offset.dy);
  }
}

extension AlignExt on Alignment {
  ///将一个对齐量转为内部对齐值
  ///一般用于在Rect 内部绘制文字对齐时使用
  Alignment get asInnerAlign {
    if (x > 0) {
      if (y > 0) {
        return Alignment.bottomRight;
      }
      if (y < 0) {
        return Alignment.topRight;
      }
      return Alignment.centerRight;
    }
    if (x < 0) {
      if (y > 0) {
        return Alignment.bottomLeft;
      }
      if (y < 0) {
        return Alignment.topLeft;
      }
      return Alignment.centerLeft;
    } else {
      if (y > 0) {
        return Alignment.bottomCenter;
      }
      if (y < 0) {
        return Alignment.topCenter;
      }
    }
    return Alignment.center;
  }
}
