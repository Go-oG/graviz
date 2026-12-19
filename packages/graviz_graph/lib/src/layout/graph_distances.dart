import 'dart:typed_data';

import 'package:dart_graph/dart_graph.dart';

/// 只包含给定节点的无向邻接表，MDS 和径向布局均按边数计算距离
List<Int32List> buildUndirectedAdjacency<V, E>(
  Graph<V, E> graph,
  List<Vertex<V>> nodes,
) {
  final n = nodes.length;
  final indices = {for (var i = 0; i < n; i++) nodes[i].id: i};
  final adj = List<List<int>>.generate(n, (_) => <int>[], growable: false);
  for (final edge in graph.edgeIterator) {
    final from = indices[edge.from];
    final to = indices[edge.to];
    if (from == null || to == null || from == to) continue;
    adj[from].add(to);
    adj[to].add(from);
  }
  return List<Int32List>.generate(
    n,
    (i) => Int32List.fromList(adj[i]),
    growable: false,
  );
}

// 所有边长均为 1，全源 BFS 与 AntV 的 Johnson 算法得到相同的跳数
Float64List allPairsHops(List<Int32List> adjacency) {
  final n = adjacency.length;
  final flat = Float64List(n * n)..fillRange(0, n * n, double.infinity);
  final queue = Int32List(n);

  for (var source = 0; source < n; source++) {
    final rowOff = source * n;
    flat[rowOff + source] = 0.0;
    queue[0] = source;
    var head = 0;
    var tail = 1;
    while (head < tail) {
      final current = queue[head++];
      final nextDist = flat[rowOff + current] + 1.0;
      final neighbors = adjacency[current];
      for (var k = 0; k < neighbors.length; k++) {
        final next = neighbors[k];
        if (flat[rowOff + next].isFinite) continue;
        flat[rowOff + next] = nextDist;
        queue[tail++] = next;
      }
    }
  }

  return flat;
}
