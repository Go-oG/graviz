import 'package:flutter/animation.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

final class ForceGraph<V, E> {
  final Graph<V, E> graph;
  final GraphLayoutRuntime<V, E, GForceVertexAttr, GForceEdgeAttr> layout;

  ForceGraph(this.graph, this.layout);

  GForceVertexAttr vertexAttr(Vertex<V> v) => layout[v];

  GForceVertexAttr vertexAttrOf(String vertexId) =>
      layout[graph.vertexOf(vertexId)];

  GForceEdgeAttr edgeAttr(Edge<E> e) => layout.edgeAttr(e);

  GForceEdgeAttr edgeAttrOf(String edgeId) =>
      layout.edgeAttr(graph.edgeOf(edgeId));

  late final List<Vertex<V>> vertices = List<Vertex<V>>.unmodifiable(
    graph.vertexIterator,
  );

  late final List<GForceVertexAttr> vertexAttrs =
      List<GForceVertexAttr>.generate(
        vertices.length,
        (i) => layout[vertices[i]]..index = i,
        growable: false,
      );

  late final List<Edge<E>> edges = List<Edge<E>>.unmodifiable(
    graph.edgeIterator,
  );
}

class GraphForceLayout<V, E>
    extends
        DynamicGraphLayout<
          GForceSimulation<V, E>,
          V,
          E,
          GForceVertexAttr,
          GForceEdgeAttr
        > {
  final List<GForce> forces;
  final List<Num> center;
  final double alpha;
  final double alphaMin;
  final double? alphaDecay;
  final double alphaTarget;
  final double velocityDecay;
  final bool optPerformance;
  GForceSimulation<V, E>? _simulation;
  final _dragPins = <Vertex<V>, (GForceVertexAttr, double?, double?)>{};

  GraphForceLayout(
    this.forces, {
    this.center = const [Num.percent(0.5), Num.percent(0.5)],
    this.alpha = 1,
    this.alphaMin = 0.001,
    this.alphaDecay,
    this.alphaTarget = 0,
    this.velocityDecay = 0.1,
    this.optPerformance = false,
    super.fpsRatio,
    super.maxFrameBudget,
    super.maxIterations,
    super.maxLayoutDuration,
    super.nodeSpaceFun,
    super.sort,
    super.nodeSizeFun,
  });

  void start(AnimScheduler as) => _simulation?.start(as);

  void restart(AnimScheduler as) => _simulation?.restart(as);

  Offset _center = Offset.zero;

  Offset getTranslation() => _center;

  @override
  void stopLayout() {
    super.stopLayout();
    for (final pin in _dragPins.values) {
      pin.$1.fx = pin.$2;
      pin.$1.fy = pin.$3;
    }
    _dragPins.clear();
    final simulation = _simulation;
    _simulation = null;
    if (simulation != null) {
      simulation.context.animScheduler.removeAnimation(simulation);
      simulation.dispose();
    }
  }

  @override
  Offset? nodeDragPosition(
    GraphLayoutRuntime<V, E, GForceVertexAttr, GForceEdgeAttr> runtime,
    Vertex<V> node,
  ) {
    final attr = runtime[node];
    if (!attr.hasPosition) return null;
    final off = attr.layoutOffset;
    final tx = attr.translation.dx;
    final ty = attr.translation.dy;
    final dx = attr.x + tx + (off?.dx ?? 0);
    final dy = attr.y + ty + (off?.dy ?? 0);
    return dx.isFinite && dy.isFinite ? Offset(dx, dy) : null;
  }

  @override
  void startNodeDrag(
    GraphView<V, E> view,
    GraphLayoutRuntime<V, E, GForceVertexAttr, GForceEdgeAttr> runtime,
    Vertex<V> node,
  ) {
    super.startNodeDrag(view, runtime, node);
    final attr = runtime[node];
    _dragPins[node] = (attr, attr.fx, attr.fy);
    attr.fx = attr.x;
    attr.fy = attr.y;
    final simulation = _initSimulation(
      view.context,
      ForceGraph(runtime.data, runtime),
      view.size,
    );
    _simulation = simulation;
    simulation.optPerformance = false;
    final dragTemperature = alphaMin > 0.3 ? alphaMin : 0.3;
    simulation.temperature(dragTemperature).temperaTarget(dragTemperature);
    simulation.repaint = view.scheduleRefreshNodePositions;
    simulation.onEnd = () {
      if (identical(_simulation, simulation)) _simulation = null;
    };
    simulation.start(view.context.animScheduler);
  }

  @override
  void dragNode(
    GraphView<V, E> view,
    GraphLayoutRuntime<V, E, GForceVertexAttr, GForceEdgeAttr> runtime,
    Vertex<V> node,
    Offset position,
  ) {
    final attr = runtime[node];
    final point =
        position - attr.translation - (attr.layoutOffset ?? Offset.zero);
    attr.fx = attr.x = point.dx;
    attr.fy = attr.y = point.dy;
    attr.vx = attr.vy = 0;
    if (runtime.pinnedPositions.containsKey(node.id)) {
      runtime.pinnedPositions[node.id] = position;
    }
  }

  @override
  void endNodeDrag(
    GraphView<V, E> view,
    GraphLayoutRuntime<V, E, GForceVertexAttr, GForceEdgeAttr> runtime,
    Vertex<V> node,
  ) {
    final pin = _dragPins.remove(node);
    if (pin == null) return;
    pin.$1.fx = pin.$2;
    pin.$1.fy = pin.$3;
    applyNodePin(view, runtime, node);
    _simulation?.temperaTarget(alphaTarget);
    _simulation?.optPerformance = optPerformance;
  }

  @override
  bool isNodePinned(
    GraphLayoutRuntime<V, E, GForceVertexAttr, GForceEdgeAttr> runtime,
    Vertex<V> node,
  ) =>
      super.isNodePinned(runtime, node) ||
      runtime[node].fx != null ||
      runtime[node].fy != null;

  @override
  bool unpinNode(
    GraphLayoutRuntime<V, E, GForceVertexAttr, GForceEdgeAttr> runtime,
    Vertex<V> node,
  ) {
    final changed = isNodePinned(runtime, node);
    super.unpinNode(runtime, node);
    runtime[node].fx = runtime[node].fy = null;
    return changed;
  }

  @override
  void onNodePinChanged(
    GraphView<V, E> view,
    GraphLayoutRuntime<V, E, GForceVertexAttr, GForceEdgeAttr> runtime,
  ) {
    stopLayout();
    final simulation = _initSimulation(
      view.context,
      ForceGraph(runtime.data, runtime),
      view.size,
    );
    _simulation = simulation;
    simulation.temperature(alphaMin > 0.3 ? alphaMin : 0.3);
    simulation.repaint = view.scheduleRefreshNodePositions;
    simulation.onEnd = () {
      if (identical(_simulation, simulation)) _simulation = null;
    };
    simulation.start(view.context.animScheduler);
  }

  GForceSimulation<V, E> _initSimulation(
    Context context,
    ForceGraph<V, E> graph,
    Size viewSize,
  ) {
    final simulation = GForceSimulation<V, E>(context, () {}, graph);
    simulation.optPerformance = optPerformance;
    simulation.viewSize = viewSize;

    simulation.temperature(alpha);
    simulation.minTemperature(alphaMin);
    simulation.temperaTarget(alphaTarget);
    simulation.velocityDecay(velocityDecay);
    if (alphaDecay != null) {
      simulation.temperatureDecay(alphaDecay!);
    }
    for (var f in forces) {
      simulation.addForce(f);
    }
    return simulation;
  }

  @override
  GForceVertexAttr buildVertexAttr(ele, Vertex<V> vertex) =>
      GForceVertexAttr(vertex.id, getNodeSize(ele, vertex));

  static Type _typeOf<T>() => T;

  @override
  GForceEdgeAttr buildEdgeAttr(Edge<E> edge) => GForceEdgeAttr(
    edge,
    useDefaultDragPosition: runtimeType == _typeOf<GraphForceLayout<V, E>>(),
  );

  @override
  GForceSimulation<V, E> onBuildTickData(view, layout) {
    final viewSize = view.size;
    final graph = ForceGraph<V, E>(layout.data, layout);
    final context = view.context;
    _center = Offset(
      center[0].resolve(viewSize.width),
      center[1].resolve(viewSize.height),
    );
    for (final vertex in layout.unmodifiedVertices) {
      layout[vertex].translation = _center;
      applyNodePin(view as GraphView<V, E>, layout, vertex);
    }
    return _simulation = _initSimulation(context, graph, viewSize);
  }

  @override
  HandleResult onTickLayout(
    view,
    dr,
    int tickIndex,
    double deltaTime,
    GForceSimulation<V, E> tickData,
  ) {
    if (!identical(view.renderData, dr)) return HandleResult.stopped;
    tickData.tick(iterations: 1, byUser: false);
    return tickData.shouldStopAfterTick()
        ? HandleResult.stopped
        : HandleResult.continuance;
  }

  @override
  void onTickLoopEnd(
    view,
    dr,
    LayoutCallback refresher,
    GForceSimulation<V, E> tickData,
  ) {
    if (identical(_simulation, tickData)) {
      _simulation = null;
    }
    tickData.dispose();
  }
}

final class GForceVertexAttr extends Rect2LayoutAttr {
  final String vertexId;

  ///绘制时应用中心偏移，力模拟仍使用原始坐标
  Offset translation = Offset.zero;

  @override
  Normalized get normalizedX => Normalized(x + translation.dx);

  @override
  Normalized get normalizedY => Normalized(y + translation.dy);

  double? fx;
  double? fy;

  double vx = 0;
  double vy = 0;
  int index = 0;

  GForceVertexAttr(this.vertexId, Size size)
    : super(width: size.width, height: size.height) {
    x = double.nan;
    y = double.nan;
  }
}

final class GForceEdgeAttr<E> extends LayoutAttr {
  final Edge<E> edge;
  final bool _useDefaultDragPosition;
  int index = 0;

  Offset fromPos = Offset.zero;
  Offset toPos = Offset.zero;

  GraphLayoutRuntime? _cachedRuntime;
  Vertex<dynamic>? _fromVertex;
  Vertex<dynamic>? _toVertex;
  GForceVertexAttr? _fromAttr;
  GForceVertexAttr? _toAttr;

  GForceEdgeAttr(this.edge, {bool useDefaultDragPosition = false})
    : _useDefaultDragPosition = useDefaultDragPosition;

  bool _syncEndpoints(GraphLayout layout, GraphLayoutRuntime runtime) {
    if (!identical(_cachedRuntime, runtime)) {
      _cachedRuntime = runtime;
      final fromV = runtime.data.vertexOfNull(edge.from);
      final toV = runtime.data.vertexOfNull(edge.to);
      _fromVertex = fromV;
      _toVertex = toV;
      if (_useDefaultDragPosition) {
        final fromRaw = (fromV == null || runtime.element(fromV) == null)
            ? null
            : runtime[fromV];
        final toRaw = (toV == null || runtime.element(toV) == null)
            ? null
            : runtime[toV];
        _fromAttr = fromRaw is GForceVertexAttr ? fromRaw : null;
        _toAttr = toRaw is GForceVertexAttr ? toRaw : null;
      } else {
        _fromAttr = null;
        _toAttr = null;
      }
    }
    if (_useDefaultDragPosition) {
      final fromAttr = _fromAttr;
      final toAttr = _toAttr;
      if (fromAttr == null ||
          !fromAttr.hasPosition ||
          toAttr == null ||
          !toAttr.hasPosition) {
        return false;
      }
      final fromOff = fromAttr.layoutOffset;
      final fx = fromAttr.x + fromAttr.translation.dx + (fromOff?.dx ?? 0);
      final fy = fromAttr.y + fromAttr.translation.dy + (fromOff?.dy ?? 0);
      final toOff = toAttr.layoutOffset;
      final tx = toAttr.x + toAttr.translation.dx + (toOff?.dx ?? 0);
      final ty = toAttr.y + toAttr.translation.dy + (toOff?.dy ?? 0);
      if (!fx.isFinite || !fy.isFinite || !tx.isFinite || !ty.isFinite) {
        return false;
      }
      fromPos = Offset(fx, fy);
      toPos = Offset(tx, ty);
      return true;
    }

    final fromV = _fromVertex;
    final toV = _toVertex;
    if (fromV == null || toV == null) return false;
    final start = layout.nodeDragPosition(runtime, fromV);
    final end = layout.nodeDragPosition(runtime, toV);
    if (start == null || end == null) return false;
    fromPos = start;
    toPos = end;
    return true;
  }

  @override
  bool updateShapePosition(MarkView view, MarkElement element) {
    if (view is! GraphView || element.shape.runtimeType != LineShape) {
      return false;
    }
    final runtime = view.renderData;
    if (runtime == null) return false;
    if (!_syncEndpoints(view.graphLayout, runtime)) return false;
    final dx = fromPos.dx - toPos.dx;
    final dy = fromPos.dy - toPos.dy;
    if (dx * dx + dy * dy < 0.01) return false;
    (element.shape as LineShape).updateGeometry(fromPos, toPos);
    return true;
  }

  @override
  Shape toShape(view, element, shapeType, lineStyle, List<double> dash) {
    if (view is GraphView) {
      final runtime = view.renderData;
      if (runtime != null && !_syncEndpoints(view.graphLayout, runtime)) {
        return EmptyShape();
      }
    }
    final dx = fromPos.dx - toPos.dx;
    final dy = fromPos.dy - toPos.dy;
    if (dx * dx + dy * dy < 0.01) {
      return EmptyShape();
    }
    return LineShape(fromPos, toPos, dash: dash);
  }
}
