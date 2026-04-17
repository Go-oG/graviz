import 'package:graviz/graviz.dart';

enum GTraversalDirection { outgoing, incoming, both }

/// 无向边在任一方向下均可双向遍历
Map<String, List<(String, Edge<E>)>> graphAdjacency<V, E>(Graph<V, E> graph, GTraversalDirection direction) {
  final result = <String, List<(String, Edge<E>)>>{for (final node in graph.vertexIterator) node.id: []};
  for (final edge in graph.edgeIterator) {
    if (!edge.directed || direction != GTraversalDirection.incoming) {
      result[edge.from]?.add((edge.to, edge));
    }
    if (!edge.directed || direction != GTraversalDirection.outgoing) {
      result[edge.to]?.add((edge.from, edge));
    }
  }
  return result;
}
