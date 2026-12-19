import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

import 'hit_test.dart';

/// 单个图的选择状态，按标识去重且不持有视图或布局运行时
class GSelectionModel<V, E> extends ChangeNotifier {
  final Graph<V, E> graph;
  Map<String, Vertex<V>> _nodes = {};
  Map<String, Edge<E>> _edges = {};

  GSelectionModel(this.graph);

  /// 返回只读快照，后续选择操作不会修改已返回的集合
  Set<Vertex<V>> get selectedNodes => Set.unmodifiable(_nodes.values);
  Set<Edge<E>> get selectedEdges => Set.unmodifiable(_edges.values);
  bool get isEmpty => _nodes.isEmpty && _edges.isEmpty;
  bool get isNotEmpty => !isEmpty;

  bool containsNode(Vertex<V> node) => _nodes.containsKey(node.id);
  bool containsEdge(Edge<E> edge) => _edges.containsKey(edge.id);

  /// 一次替换节点和边的选择，未指定的集合会清空
  /// 输入按标识解析为当前图中的数据，不存在的标识会抛出参数异常
  bool replace({
    Iterable<Vertex<V>> nodes = const [],
    Iterable<Edge<E>> edges = const [],
  }) {
    return _update(_resolveNodes(nodes), _resolveEdges(edges));
  }

  bool add({
    Iterable<Vertex<V>> nodes = const [],
    Iterable<Edge<E>> edges = const [],
  }) {
    return _update(
      {..._nodes, ..._resolveNodes(nodes)},
      {..._edges, ..._resolveEdges(edges)},
    );
  }

  bool remove({
    Iterable<Vertex<V>> nodes = const [],
    Iterable<Edge<E>> edges = const [],
  }) {
    final nextNodes = Map<String, Vertex<V>>.of(_nodes);
    final nextEdges = Map<String, Edge<E>>.of(_edges);
    for (final node in nodes) {
      nextNodes.remove(node.id);
    }
    for (final edge in edges) {
      nextEdges.remove(edge.id);
    }
    return _update(nextNodes, nextEdges);
  }

  /// 同一批输入中的重复标识只切换一次
  bool toggle({
    Iterable<Vertex<V>> nodes = const [],
    Iterable<Edge<E>> edges = const [],
  }) {
    final toggledNodes = _resolveNodes(nodes);
    final toggledEdges = _resolveEdges(edges);
    final nextNodes = Map<String, Vertex<V>>.of(_nodes);
    final nextEdges = Map<String, Edge<E>>.of(_edges);
    for (final node in toggledNodes.values) {
      if (nextNodes.remove(node.id) == null) nextNodes[node.id] = node;
    }
    for (final edge in toggledEdges.values) {
      if (nextEdges.remove(edge.id) == null) nextEdges[edge.id] = edge;
    }
    return _update(nextNodes, nextEdges);
  }

  /// 忽略其他图或已过期的命中结果
  bool selectHit(GraphHitResult<V, E> hit, {bool additive = false}) {
    if (!hit.isCurrent || !identical(hit.runtime.data, graph)) return false;
    return switch (hit) {
      GraphNodeHitResult<V, E>(:final node) =>
        additive ? add(nodes: [node]) : replace(nodes: [node]),
      GraphEdgeHitResult<V, E>(:final edge) =>
        additive ? add(edges: [edge]) : replace(edges: [edge]),
    };
  }

  bool clear() => _update({}, {});

  /// 图数据修改后清除已删除的选择，并更新同标识的数据引用
  bool synchronize() {
    final nodes = <String, Vertex<V>>{};
    final edges = <String, Edge<E>>{};
    for (final id in _nodes.keys) {
      final node = graph.vertexOfNull(id);
      if (node != null) nodes[id] = node;
    }
    for (final id in _edges.keys) {
      final edge = graph.edgeOfNull(id);
      if (edge != null) edges[id] = edge;
    }
    return _update(nodes, edges);
  }

  Map<String, Vertex<V>> _resolveNodes(Iterable<Vertex<V>> nodes) => {
    for (final node in nodes)
      node.id:
          graph.vertexOfNull(node.id) ??
          (throw ArgumentError.value(node.id, 'nodes', '节点不属于当前图')),
  };

  Map<String, Edge<E>> _resolveEdges(Iterable<Edge<E>> edges) => {
    for (final edge in edges)
      edge.id:
          graph.edgeOfNull(edge.id) ??
          (throw ArgumentError.value(edge.id, 'edges', '边不属于当前图')),
  };

  bool _update(Map<String, Vertex<V>> nodes, Map<String, Edge<E>> edges) {
    if (_sameEntries(_nodes, nodes) && _sameEntries(_edges, edges)) {
      return false;
    }
    _nodes = nodes;
    _edges = edges;
    notifyListeners();
    return true;
  }

  bool _sameEntries<T>(Map<String, T> current, Map<String, T> next) =>
      current.length == next.length &&
      current.entries.every((entry) => identical(next[entry.key], entry.value));

  @override
  void dispose() {
    _nodes.clear();
    _edges.clear();
    super.dispose();
  }
}
