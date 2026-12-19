import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

abstract class DynamicGraphLayout<
  D,
  RV,
  RE,
  VL extends LayoutAttr,
  EL extends LayoutAttr
>
    extends GraphLayout<RV, RE, VL, EL>
    with
        IterativeLayoutMixin<
          D,
          Graph<RV, RE>,
          Vertex<RV>,
          Edge<RE>,
          GraphLayoutRuntime<RV, RE, VL, EL>
        > {
  @override
  final int maxIterations;
  @override
  final Duration? maxLayoutDuration;
  @override
  final Duration maxFrameBudget;
  @override
  final double fpsRatio;

  DynamicGraphLayout({
    this.maxIterations = 300,
    this.fpsRatio = 60.0,
    this.maxFrameBudget = const Duration(milliseconds: 12),
    this.maxLayoutDuration,
    super.nodeSpaceFun,
    super.sort,
    super.nodeSizeFun,
  });

  @override
  bool get isDynamicLayout => true;
}

abstract class RectDynamicGraphLayout<D, V, E>
    extends DynamicGraphLayout<D, V, E, Rect2LayoutAttr, LineLayoutAttr> {
  RectDynamicGraphLayout({
    super.nodeSpaceFun,
    super.sort,
    super.maxIterations = 200,
    super.fpsRatio,
    super.maxFrameBudget,
    super.maxLayoutDuration,
    super.nodeSizeFun,
  });

  @override
  LineLayoutAttr buildEdgeAttr(Edge<E> edge) => EdgeLineAttr<V, E>();

  @override
  Rect2LayoutAttr buildVertexAttr(ele, Vertex<V> vertex) {
    final size = getNodeSize(ele, vertex);
    return Rect2LayoutAttr(width: size.width, height: size.height);
  }
}
