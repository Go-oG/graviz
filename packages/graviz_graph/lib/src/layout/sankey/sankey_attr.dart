import 'dart:ui';

import 'package:flutter/foundation.dart' show internal;
import 'package:graviz/graviz.dart';

///=======布局参数===========
final class SankeyVAttr<V, E> extends LayoutAttr {
  final Vertex<V> vertex;
  final double? fixValue;

  SankeyVAttr(this.vertex, {this.fixValue});

  List<Edge<E>> sourceLinks = [];
  List<Edge<E>> targetLinks = [];

  @internal
  final List<SankeyEAttr<V, E>> sourceLinkAttrs = [];
  @internal
  final List<SankeyEAttr<V, E>> targetLinkAttrs = [];

  late int layer;
  int depth = 0;
  int treeHeight = 0;
  int index = 0;
  double value = 0;

  ///leftTop
  double x0 = 0;
  double y0 = 0;
  double x1 = 0;
  double y1 = 0;

  @override
  Shape toShape(view, ele, shapeType, lineStyle, dash) =>
      RectShape(left: x0, top: y0, right: x1, bottom: y1, dash: dash);
}

final class SankeyEAttr<V, E> extends LayoutAttr {
  final Edge<E> link;
  late SankeyVAttr<V, E> source;
  late SankeyVAttr<V, E> target;
  final double smooth;
  double sourceY = 0;
  double targetY = 0;
  @internal
  double sourceOffset = 0;
  @internal
  double targetOffset = 0;
  double width = 0;
  int index = 0;
  double value;

  SankeyEAttr(this.link, {this.smooth = 0.5, required this.value});

  @override
  Shape toShape(view, ele, shapeType, lineStyle, dash) {
    return PathShape(toPath(), true);
  }

  Path toPath() {
    final path = Path();
    if (width <= 0) return path;

    final sx = source.x1;
    final tx = target.x0;
    final half = width / 2.0;

    final syTop = sourceY - half;
    final syBot = sourceY + half;
    final tyTop = targetY - half;
    final tyBot = targetY + half;

    final dx = tx - sx;
    if (dx.abs() < 1e-3) {
      path.moveTo(sx, syTop);
      path.lineTo(tx, tyTop);
      path.lineTo(tx, tyBot);
      path.lineTo(sx, syBot);
      path.close();
      return path;
    }

    final ox = dx * smooth;
    path.moveTo(sx, syTop);
    path.cubicTo(sx + ox, syTop, tx - ox, tyTop, tx, tyTop);
    path.lineTo(tx, tyBot);
    path.cubicTo(tx - ox, tyBot, sx + ox, syBot, sx, syBot);
    path.close();
    return path;
  }
}
