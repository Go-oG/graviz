import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

/// 交互测试显式提供连线几何，不依赖通用元素自动补线
class LinkedLineAttr extends LineLayoutAttr {
  final Edge<int> edge;
  LinkedLineAttr(this.edge);

  (Offset, Offset) _ends(GraphView view) {
    final runtime = view.renderData!;
    return (
      view.graphLayout.nodeDragPosition(runtime, runtime.data.vertexOf(edge.from))!,
      view.graphLayout.nodeDragPosition(runtime, runtime.data.vertexOf(edge.to))!,
    );
  }

  @override
  Shape toShape(MarkView view, MarkElement element, ShapeSpec shapeType, LineStyle lineStyle, List<double> dash) {
    final (from, to) = _ends(view as GraphView);
    return LineShape(from, to, dash: dash);
  }

  @override
  bool updateShapePosition(MarkView view, MarkElement element) {
    if (element.shape is! LineShape) return false;
    final (from, to) = _ends(view as GraphView);
    (element.shape as LineShape).updateGeometry(from, to);
    return true;
  }
}

class LinkedCircularLayout extends GCircularLayout<int, int> {
  LinkedCircularLayout() : super(radius: const Num.percent(0.25));

  @override
  LineLayoutAttr buildEdgeAttr(Edge<int> edge) => LinkedLineAttr(edge);
}
