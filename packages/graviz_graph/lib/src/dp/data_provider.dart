import 'dart:async';

import 'package:graviz/graviz.dart';

abstract class GraphDataProvider<V, E> extends DataProvider<Vertex<V>> {
  late Graph<V, E> graph;

  GraphDataProvider({
    super.initialData,
    super.isolateManager,
    super.isolateThreshold,
    super.mergeDuration,
    super.syncEvent,
    super.transform,
  });

  @override
  Future<List<Vertex<V>>> onBuildDataTable() async {
    graph = await buildGraph();
    return graph.vertexIterator.toList();
  }

  FutureOr<Graph<V, E>> buildGraph();
}

class ConstGraphDataProvider<V, E> extends GraphDataProvider<V, E> {
  final Graph<V, E> _graph;

  ConstGraphDataProvider(
    this._graph, {
    super.isolateManager,
    super.isolateThreshold,
    super.mergeDuration,
    super.syncEvent,
    super.transform,
  }) : super();

  @override
  FutureOr<Graph<V, E>> buildGraph() => _graph;
}
