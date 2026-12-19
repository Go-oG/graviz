import 'package:graviz/graviz.dart';

import '../graph_view.dart';
import 'selection_highlight.dart';
import 'traversal.dart';

/// 直接使用 dart_graph 提供的路径算法
enum GraphPathAlg {
  dijkstra,
  aStar,
  bellmanFord,
  johnson;

  bool get supportNegativeWeight => this == bellmanFord || this == johnson;
}

/// 按起点到终点顺序保存最短路径和累计代价
final class GraphPathResult<V, E> {
  final List<Vertex<V>> nodes;
  final List<Edge<E>> edges;
  final double cost;

  GraphPathResult({
    required Iterable<Vertex<V>> nodes,
    required Iterable<Edge<E>> edges,
    required this.cost,
  }) : nodes = List.unmodifiable(nodes),
       edges = List.unmodifiable(edges);
}

/// 两次点击选择起终点，按配置的算法、方向和边权查询路径
class GPathHighlightInteraction<V, E>
    extends GSelectHighlightInteraction<V, E> {
  final GraphPathAlg algorithm;
  final GTraversalDir direction;
  final bool useEdgeWeights;
  final double Function(Edge<E>)? edgeWeight;

  /// 仅用于 A*，省略时为零估计
  /// 终点估值为零且不高估剩余代价时才能保证最短路径
  final HeuristicCallback<V>? heuristic;
  Vertex<V>? _start;
  Vertex<V>? _end;
  GraphPathResult<V, E>? _path;
  int _lastVertexCount = -1;
  int _lastEdgeCount = -1;
  List<double> _lastPathWeights = const [];

  double _pathEdgeWeight(int index) =>
      index < _lastPathWeights.length ? _lastPathWeights[index] : double.nan;
  GPathHighlightInteraction({
    required super.selection,
    super.markId,
    super.enable,
    super.activeState,
    super.inactiveState,
    super.events = const [TriggerEvent.tap],
    this.algorithm = GraphPathAlg.dijkstra,
    this.direction = GTraversalDir.outgoing,
    this.useEdgeWeights = false,
    this.edgeWeight,
    this.heuristic,
  });

  Vertex<V>? get start => _start;
  Vertex<V>? get end => _end;
  GraphPathResult<V, E>? get path => _path;

  GraphPathResult<V, E>? findPath(Vertex<V> start, Vertex<V> end) {
    final graph = highlighted.graph;
    if (!graph.hasVertex(start.id) || !graph.hasVertex(end.id)) {
      throw ArgumentError('起点和终点必须属于当前图');
    }

    // 内部标识与业务标识隔离，单趟校验并构建查询图，避免构造中间 costs/adjacency 表
    final vertices = <String, Vertex<Vertex<V>>>{};
    var vid = 0;
    for (final node in graph.vertexIterator) {
      vertices[node.id] = Vertex(id: (vid++).toString(), data: node);
    }
    final queryGraph = Graph<Vertex<V>, Edge<E>>(
      directed: true,
      vertices: vertices.values,
      allowSelfLoop: graph.allowSelfLoop,
    );
    var eid = 0;
    final allowNegative = algorithm.supportNegativeWeight;
    final customWeight = edgeWeight;
    for (final edge in graph.edgeIterator) {
      final cost =
          customWeight?.call(edge) ?? (useEdgeWeights ? edge.weight : 1.0);
      if (!cost.isFinite || (cost < 0 && !allowNegative)) {
        throw ArgumentError.value(
          cost,
          'edgeWeight',
          '边权必须有限，当前算法${allowNegative ? '允许负权' : '要求非负'}',
        );
      }
      final fromV = vertices[edge.from];
      final toV = vertices[edge.to];
      if (fromV == null || toV == null) continue;
      // 双向遍历展开为独立有向边，使 Johnson 能分别重赋权两个方向
      if (!edge.directed || direction != GTraversalDir.incoming) {
        queryGraph.addEdge(
          id: (eid++).toString(),
          fromVid: fromV.id,
          toVid: toV.id,
          weight: cost,
          value: edge,
        );
      }
      if (!edge.directed || direction != GTraversalDir.outgoing) {
        queryGraph.addEdge(
          id: (eid++).toString(),
          fromVid: toV.id,
          toVid: fromV.id,
          weight: cost,
          value: edge,
        );
      }
    }
    final source = vertices[start.id]!;
    final target = vertices[end.id]!;
    final queryPath = switch (algorithm) {
      GraphPathAlg.dijkstra => queryGraph.shortestPathTo(source, target)?.path,
      GraphPathAlg.aStar => queryGraph.aStar(
        source,
        target,
        heuristic: (current, goal) {
          final estimate = heuristic?.call(current.data!, goal.data!) ?? 0.0;
          if (!estimate.isFinite) {
            throw ArgumentError.value(estimate, 'heuristic', '启发值必须有限');
          }
          return estimate;
        },
      ),
      GraphPathAlg.bellmanFord =>
        queryGraph.shortestPathByBellmanFord(source, target)?.path,
      GraphPathAlg.johnson =>
        queryGraph.shortestPathsByJohnson()[source]?[target],
    };
    if (queryPath == null) return null;
    final edges = queryPath.map((edge) => edge.data!).toList(growable: false);
    final nodes = <Vertex<V>>[graph.vertexOf(start.id)];
    var current = start.id;
    var totalCost = 0.0;
    for (var i = 0; i < queryPath.length; i++) {
      final edge = edges[i];
      totalCost += queryPath[i].weight;
      current = edge.from == current ? edge.to : edge.from;
      nodes.add(graph.vertexOf(current));
    }
    return GraphPathResult(nodes: nodes, edges: edges, cost: totalCost);
  }

  GraphPathResult<V, E>? showPath(Vertex<V> start, Vertex<V> end) {
    final graph = highlighted.graph;
    final result = findPath(start, end);
    _start = graph.vertexOf(start.id);
    _end = graph.vertexOf(end.id);
    _path = result;
    _lastVertexCount = graph.vertexCount;
    _lastEdgeCount = graph.edgeCount;
    _lastPathWeights =
        result?.edges.map((edge) => edge.weight).toList(growable: false) ??
        const [];
    final changed = highlighted.replace(
      nodes: result?.nodes ?? [_start!, _end!],
      edges: result?.edges ?? const [],
    );
    if (!changed) refreshHighlight();
    return result;
  }

  void clear() {
    if (_start == null &&
        _end == null &&
        _path == null &&
        highlighted.isEmpty &&
        !hasOwnedStates) {
      return;
    }
    _start = _end = null;
    _path = null;
    _lastVertexCount = -1;
    _lastEdgeCount = -1;
    _lastPathWeights = const [];
    final changed = highlighted.clear();
    if (!changed && hasOwnedStates) refreshHighlight();
  }

  @override
  void onTap(Context c, GestureEvent event) {
    if (!enable) return;
    final hit = hitNode(c, event.position);
    if (hit == null) {
      clear();
    } else if (_start == null || _end != null) {
      _start = hit.node;
      _end = null;
      _path = null;
      highlighted.replace(nodes: [hit.node]);
    } else {
      showPath(_start!, hit.node);
    }
  }

  bool _isTopologySame(Graph<V, E> graph) {
    if (graph.vertexCount != _lastVertexCount ||
        graph.edgeCount != _lastEdgeCount) {
      return false;
    }
    if (_start != null && !identical(graph.vertexOfNull(_start!.id), _start)) {
      return false;
    }
    if (_end != null && !identical(graph.vertexOfNull(_end!.id), _end)) {
      return false;
    }
    final edges = _path?.edges;
    if (edges != null) {
      for (var i = 0; i < edges.length; i++) {
        final edge = edges[i];
        if (!identical(graph.edgeOfNull(edge.id), edge) ||
            !graph.hasVertex(edge.from) ||
            !graph.hasVertex(edge.to) ||
            (useEdgeWeights && edge.weight != _pathEdgeWeight(i))) {
          return false;
        }
      }
    }
    return true;
  }

  @override
  void onGraphLayoutChanged(GraphView<V, E> view) {
    final graph = highlighted.graph;
    if (isViewRuntimeSynced(view) && _isTopologySame(graph)) return;

    if ((_start != null && !graph.hasVertex(_start!.id)) ||
        (_end != null && !graph.hasVertex(_end!.id))) {
      clear();
      return;
    }
    if (_start != null && _end != null && !view.isDisposed) {
      showPath(_start!, _end!);
      return;
    }
    super.onGraphLayoutChanged(view);
  }
}
