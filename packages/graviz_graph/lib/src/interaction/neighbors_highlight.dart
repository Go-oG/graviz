import 'dart:collection';
import 'dart:ui';

import 'package:graviz/graviz.dart';

import '../graph_view.dart';
import 'selection_highlight.dart';
import 'traversal.dart';

/// 沿指定方向高亮多跳邻居与遍历到的关联边
class GNeighborsHighlightInteraction<V, E>
    extends GSelectHighlightInteraction<V, E> {
  final GTraversalDir direction;
  final int hops;
  final bool toggleOnTap;

  String? _rootId;
  Vertex<V>? _lastRoot;
  int _lastVertexCount = -1;
  int _lastEdgeCount = -1;
  List<Edge<E>> _lastEdges = const [];

  GNeighborsHighlightInteraction({
    required super.selection,
    this.direction = GTraversalDir.both,
    this.hops = 1,
    this.toggleOnTap = true,
    super.markId,
    super.enable,
    super.activeState,
    super.inactiveState,
    super.events = const [TriggerEvent.hover],
  }) {
    if (hops < 0) throw ArgumentError.value(hops, 'hops');
  }

  bool _isTopologySame(Graph<V, E> graph) {
    if (graph.vertexCount != _lastVertexCount ||
        graph.edgeCount != _lastEdgeCount) {
      return false;
    }
    if (_rootId != null &&
        !identical(graph.vertexOfNull(_rootId!), _lastRoot)) {
      return false;
    }
    for (var i = 0; i < _lastEdges.length; i++) {
      final edge = _lastEdges[i];
      if (!identical(graph.edgeOfNull(edge.id), edge) ||
          !graph.hasVertex(edge.from) ||
          !graph.hasVertex(edge.to)) {
        return false;
      }
    }
    return true;
  }

  void highlightNode(Vertex<V> node) {
    final graph = highlighted.graph;
    final root = graph.vertexOfNull(node.id);
    if (root == null) throw ArgumentError.value(node.id, 'node');

    final Iterable<Vertex<V>> nodes;
    final Iterable<Edge<E>> edges;

    if (hops == 0) {
      nodes = [root];
      edges = const [];
    } else if (hops == 1) {
      // 1 跳只需单趟扫描边集，避免构建整图邻接表
      final nodeMap = <String, Vertex<V>>{root.id: root};
      final edgeList = <Edge<E>>[];
      for (final edge in graph.edgeIterator) {
        var matched = false;
        if (edge.from == root.id &&
            (!edge.directed || direction != GTraversalDir.incoming)) {
          final target = graph.vertexOfNull(edge.to);
          if (target != null) nodeMap[target.id] = target;
          matched = true;
        }
        if (edge.to == root.id &&
            (!edge.directed || direction != GTraversalDir.outgoing)) {
          final source = graph.vertexOfNull(edge.from);
          if (source != null) nodeMap[source.id] = source;
          matched = true;
        }
        if (matched) edgeList.add(edge);
      }
      nodes = nodeMap.values;
      edges = edgeList;
    } else {
      final adjacency = graphAdjacency(graph, direction);
      final distances = <String, int>{root.id: 0};
      final edgeMap = <String, Edge<E>>{};
      final queue = Queue<String>()..add(root.id);
      while (queue.isNotEmpty) {
        final current = queue.removeFirst();
        final depth = distances[current]!;
        if (depth >= hops) continue;
        for (final (next, edge) in adjacency[current]!) {
          edgeMap[edge.id] = edge;
          if (!distances.containsKey(next)) {
            distances[next] = depth + 1;
            queue.add(next);
          }
        }
      }
      nodes = distances.keys.map(graph.vertexOf);
      edges = edgeMap.values;
    }

    final List<Edge<E>> edgeListSnapshot = edges is List<Edge<E>>
        ? edges
        : edges.toList(growable: false);
    _rootId = root.id;
    _lastRoot = root;
    _lastVertexCount = graph.vertexCount;
    _lastEdgeCount = graph.edgeCount;
    _lastEdges = edgeListSnapshot;
    final changed = highlighted.replace(nodes: nodes, edges: edgeListSnapshot);
    if (!changed) refreshHighlight();
  }

  void clear() {
    if (_rootId == null && highlighted.isEmpty && !hasOwnedStates) return;
    _rootId = null;
    _lastRoot = null;
    _lastVertexCount = -1;
    _lastEdgeCount = -1;
    _lastEdges = const [];
    final changed = highlighted.clear();
    if (!changed && hasOwnedStates) refreshHighlight();
  }

  void _handle(Context c, Offset position, {bool toggle = false}) {
    if (!enable) return;
    final hit = hitNode(c, position);
    if (hit == null) {
      clear();
      return;
    }
    if (toggle && toggleOnTap && _rootId == hit.node.id) {
      clear();
      return;
    }
    // 悬停在同一节点且图拓扑及运行时未变时直接短路，避免每帧全图重算
    if (!toggle &&
        _rootId == hit.node.id &&
        _isTopologySame(highlighted.graph) &&
        highlighted.containsNode(hit.node) &&
        isViewRuntimeSynced(hit.view)) {
      return;
    }
    highlightNode(hit.node);
  }

  @override
  void onHoverStart(Context c, GestureEvent event) =>
      _handle(c, event.position);

  @override
  void onHoverUpdate(Context c, GestureEvent event) =>
      _handle(c, event.position);

  @override
  void onHoverEnd(Context c, GestureEvent event) => clear();

  @override
  void onTap(Context c, GestureEvent event) =>
      _handle(c, event.position, toggle: true);

  @override
  void onGraphLayoutChanged(GraphView<V, E> view) {
    final graph = highlighted.graph;
    if (isViewRuntimeSynced(view) && _isTopologySame(graph)) return;

    final root = _rootId == null ? null : graph.vertexOfNull(_rootId!);
    if (_rootId != null && root == null) {
      clear();
      return;
    }
    if (root != null && !view.isDisposed) {
      // 运行时重建或拓扑变更（含等量替换边）时必须重新计算邻居集合
      highlightNode(root);
      return;
    }
    super.onGraphLayoutChanged(view);
  }
}
