import 'package:dart_dagre/dart_dagre.dart' as dg;
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

///层次布局
class GDagreTransform<V, E>
    extends StaticGraphLayout<V, E, DagreVertexAttr, DagreEdgeAttr> {
  @Deprecated('dart_dagre 当前始终按 multigraph 处理，此参数不会改变布局行为')
  final bool multiGraph;

  @Deprecated('dart_dagre 当前始终按 compound graph 处理，此参数不会改变布局行为')
  final bool compoundGraph;

  @Deprecated('dart_dagre 当前布局流程按有向图处理，此参数不会改变布局行为')
  final bool directedGraph;

  final dg.GraphAttr config;

  final Fun3<Vertex<V>, Vertex<V>, DagreEdgeConfig> edgeConfigFun;

  GDagreTransform(
    this.config,
    this.edgeConfigFun, {
    @Deprecated('dart_dagre 当前始终按 multigraph 处理，此参数不会改变布局行为')
    this.multiGraph = false,
    @Deprecated('dart_dagre 当前始终按 compound graph 处理，此参数不会改变布局行为')
    this.compoundGraph = true,
    @Deprecated('dart_dagre 当前布局流程按有向图处理，此参数不会改变布局行为')
    this.directedGraph = true,
    super.nodeSpaceFun,
    super.sort,
  });

  @override
  DagreEdgeAttr buildEdgeAttr(Edge<E> edge) => DagreEdgeAttr(edge);

  @override
  DagreVertexAttr buildVertexAttr(ele, Vertex<V> vertex) {
    final datum = ele.datum;
    final size = datum.size;
    double width, height;
    if (size != null) {
      width = size.width;
      height = size.height;
    } else {
      if (datum.width != null && datum.width! > 0) {
        width = datum.width!;
      } else {
        width = 48;
      }
      if (datum.height != null && datum.height! > 0) {
        height = datum.height!;
      } else {
        height = 48;
      }
    }
    final space = getNodeSpace(vertex);
    return DagreVertexAttr(
      rawWidth: width,
      rawHeight: height,
      layoutWidth: width + space,
      layoutHeight: height + space,
    );
  }

  @override
  void onLayout(
    CoreMarkView view,
    GraphLayoutRuntime<V, E, DagreVertexAttr, DagreEdgeAttr> layout,
    _,
  ) {
    final graph = layout.data;
    final layoutGraph = dg.LayoutGraph(multigraph: true, compound: true)
      ..setGraph(config.copy());
    final vertices = graph.vertexIterator.toList();
    sortIfNeed(vertices);
    for (final vertex in vertices) {
      final lr = layout[vertex];
      layoutGraph.setNode(
        vertex.id,
        dg.NodeAttr(width: lr.layoutWidth, height: lr.layoutHeight),
      );
    }
    for (var e in graph.edgeIterator) {
      final source = graph.vertexOf(e.from);
      final target = graph.vertexOf(e.to);
      final eConfig = edgeConfigFun(source, target);
      layoutGraph.setEdge(
        dg.Edge(v: source.id, w: target.id, name: e.id),
        dg.EdgeAttr(
          minLen: eConfig.minLen,
          weight: e.weight,
          labelOffset: eConfig.labelOffset,
          width: eConfig.width,
          height: eConfig.height,
          labelPos: eConfig.labelPos,
        ),
      );
    }
    dg.dagreLayout(layoutGraph);
    for (final nodeId in layoutGraph.nodes()) {
      final node = graph.vertexOf(nodeId);
      final dagreNode = layoutGraph.node(nodeId);
      if (dagreNode?.x == null || dagreNode?.y == null) {
        continue;
      }
      final lr = layout[node];
      lr.x = dagreNode!.x!;
      lr.y = dagreNode.y!;
    }
    for (final dagreEdge in layoutGraph.edges()) {
      final edgeId = dagreEdge.name;
      if (edgeId == null) {
        continue;
      }
      final edge = graph.edgeOfNull(edgeId);
      final edgeAttr = layoutGraph.edge(dagreEdge);
      if (edge != null && edgeAttr != null) {
        layout.edgeAttr(edge).dagreEdge = edgeAttr;
      }
    }
  }

  @override
  bool get isDynamicLayout => false;
}

class DagreEdgeConfig {
  final double minLen;
  final double labelOffset;
  final double width;
  final double height;
  final dg.LabelPosition labelPos;

  const DagreEdgeConfig({
    required this.minLen,
    required this.labelOffset,
    required this.width,
    required this.height,
    required this.labelPos,
  });
}

class DagreEdgeAttr extends LayoutAttr {
  Edge edge;
  dg.EdgeAttr? dagreEdge;

  DagreEdgeAttr(this.edge);

  @override
  Shape toShape(view, element, shapeType, lineStyle, dash) {
    final re = dagreEdge;
    if (re == null) {
      return EmptyShape();
    }
    return PathsShape.fromVertex(re.offsetPoints, style: lineStyle, dash: dash);
  }
}

class DagreVertexAttr extends OffsetLayoutAttr {
  final double rawWidth;
  final double rawHeight;
  final double layoutWidth;
  final double layoutHeight;
  DagreVertexAttr({
    required this.rawWidth,
    required this.rawHeight,
    double? layoutWidth,
    double? layoutHeight,
  }) : layoutWidth = layoutWidth ?? rawWidth,
       layoutHeight = layoutHeight ?? rawHeight;

  double get left => x - rawWidth / 2;

  double get top => y - rawHeight / 2;

  double get right => x + rawWidth / 2;

  double get bottom => y + rawHeight / 2;

  @override
  Future<Shape> toShape(
    view,
    element,
    shapeType,
    lineStyle,
    List<double> dash,
  ) async {
    final desc = ShapeDesc(
      element: element,
      boundary: RectBoundary(
        left: left,
        top: top,
        right: right,
        bottom: bottom,
      ),
      lineStyle: lineStyle,
      dash: dash,
    );
    final shape = await chartFactory.createShape(view, shapeType, desc);
    if (shape != null) {
      return shape;
    }
    return RectShape(left: left, top: top, right: right, bottom: bottom);
  }
}
