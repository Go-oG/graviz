import 'dart:async';
import 'dart:convert';

import 'package:graviz/graviz.dart';

import 'common.dart';
import 'data_provider.dart';

class JsonGraphDataProvider<V, E> extends GraphDataProvider<V, E> {
  final String jsonData;
  final GraphVertexBuilder<V> vertexBuilder;
  final GraphEdgeBuilder<E> edgeBuilder;
  final bool directed;
  final bool allowMultiEdge;
  final bool allowSelfLoop;
  final String verticesKey;
  final String edgesKey;
  final String vertexIdKey;
  final String vertexWeightKey;
  final String edgeIdKey;
  final String sourceKey;
  final String targetKey;
  final String edgeWeightKey;
  final String edgeDirectedKey;

  JsonGraphDataProvider(
    this.jsonData, {
    required this.vertexBuilder,
    required this.edgeBuilder,
    this.directed = false,
    this.allowMultiEdge = true,
    this.allowSelfLoop = false,
    this.verticesKey = 'nodes',
    this.edgesKey = 'links',
    this.vertexIdKey = 'id',
    this.vertexWeightKey = 'weight',
    this.edgeIdKey = 'id',
    this.sourceKey = 'source',
    this.targetKey = 'target',
    this.edgeWeightKey = 'value',
    this.edgeDirectedKey = 'directed',
    super.isolateManager,
    super.isolateThreshold,
    super.mergeDuration,
    super.syncEvent,
  });

  static JsonGraphDataProvider<GraphDataMap, GraphDataMap> map(
    String jsonData, {
    bool directed = false,
    bool allowMultiEdge = true,
    bool allowSelfLoop = false,
    String verticesKey = 'nodes',
    String edgesKey = 'links',
    String vertexIdKey = 'id',
    String vertexWeightKey = 'weight',
    String edgeIdKey = 'id',
    String sourceKey = 'source',
    String targetKey = 'target',
    String edgeWeightKey = 'value',
    String edgeDirectedKey = 'directed',
    int isolateThreshold = 512 * 1024,
    IsolateManager? isolateManager,
  }) {
    return JsonGraphDataProvider<GraphDataMap, GraphDataMap>(
      jsonData,
      vertexBuilder: mapGraphDataBuilder,
      edgeBuilder: mapGraphDataBuilder,
      directed: directed,
      allowMultiEdge: allowMultiEdge,
      allowSelfLoop: allowSelfLoop,
      verticesKey: verticesKey,
      edgesKey: edgesKey,
      vertexIdKey: vertexIdKey,
      vertexWeightKey: vertexWeightKey,
      edgeIdKey: edgeIdKey,
      sourceKey: sourceKey,
      targetKey: targetKey,
      edgeWeightKey: edgeWeightKey,
      edgeDirectedKey: edgeDirectedKey,
      isolateThreshold: isolateThreshold,
      isolateManager: isolateManager,
    );
  }

  @override
  FutureOr<Graph<V, E>> buildGraph() {
    if (jsonData.trim().isEmpty) {
      return Graph<V, E>(
        directed: directed,
        allowMultiEdge: allowMultiEdge,
        allowSelfLoop: allowSelfLoop,
      );
    }
    if (shouldUseIsolate(jsonData)) {
      return Future.sync(
        () => (isolateManager ?? IsolateManager.shared).parseJson(jsonData),
      ).then(
        (raw) => _graphFromDecodedJson<V, E>(
          raw,
          vertexBuilder: vertexBuilder,
          edgeBuilder: edgeBuilder,
          directed: directed,
          allowMultiEdge: allowMultiEdge,
          allowSelfLoop: allowSelfLoop,
          verticesKey: verticesKey,
          edgesKey: edgesKey,
          vertexIdKey: vertexIdKey,
          vertexWeightKey: vertexWeightKey,
          edgeIdKey: edgeIdKey,
          sourceKey: sourceKey,
          targetKey: targetKey,
          edgeWeightKey: edgeWeightKey,
          edgeDirectedKey: edgeDirectedKey,
        ),
      );
    }
    return graphFromJson<V, E>(
      jsonData,
      vertexBuilder: vertexBuilder,
      edgeBuilder: edgeBuilder,
      directed: directed,
      allowMultiEdge: allowMultiEdge,
      allowSelfLoop: allowSelfLoop,
      verticesKey: verticesKey,
      edgesKey: edgesKey,
      vertexIdKey: vertexIdKey,
      vertexWeightKey: vertexWeightKey,
      edgeIdKey: edgeIdKey,
      sourceKey: sourceKey,
      targetKey: targetKey,
      edgeWeightKey: edgeWeightKey,
      edgeDirectedKey: edgeDirectedKey,
    );
  }
}

JsonGraphDataProvider<GraphDataMap, GraphDataMap> jsonGraphData(
  String jsonData, {
  bool directed = false,
  bool allowMultiEdge = true,
  bool allowSelfLoop = false,
  String verticesKey = 'nodes',
  String edgesKey = 'links',
  String vertexIdKey = 'id',
  String vertexWeightKey = 'weight',
  String edgeIdKey = 'id',
  String sourceKey = 'source',
  String targetKey = 'target',
  String edgeWeightKey = 'value',
  String edgeDirectedKey = 'directed',
  int isolateThreshold = 512 * 1024,
  IsolateManager? isolateManager,
}) {
  return JsonGraphDataProvider.map(
    jsonData,
    directed: directed,
    allowMultiEdge: allowMultiEdge,
    allowSelfLoop: allowSelfLoop,
    verticesKey: verticesKey,
    edgesKey: edgesKey,
    vertexIdKey: vertexIdKey,
    vertexWeightKey: vertexWeightKey,
    edgeIdKey: edgeIdKey,
    sourceKey: sourceKey,
    targetKey: targetKey,
    edgeWeightKey: edgeWeightKey,
    edgeDirectedKey: edgeDirectedKey,
    isolateThreshold: isolateThreshold,
    isolateManager: isolateManager,
  );
}

Graph<V, E> _graphFromDecodedJson<V, E>(
  Object? raw, {
  required GraphVertexBuilder<V> vertexBuilder,
  required GraphEdgeBuilder<E> edgeBuilder,
  bool directed = false,
  bool allowMultiEdge = true,
  bool allowSelfLoop = false,
  String verticesKey = 'nodes',
  String edgesKey = 'links',
  String vertexIdKey = 'id',
  String vertexWeightKey = 'weight',
  String edgeIdKey = 'id',
  String sourceKey = 'source',
  String targetKey = 'target',
  String edgeWeightKey = 'value',
  String edgeDirectedKey = 'directed',
}) {
  if (raw is Map) {
    return graphFromMap<V, E>(
      asGraphDataMap(raw),
      vertexBuilder: vertexBuilder,
      edgeBuilder: edgeBuilder,
      directed: directed,
      allowMultiEdge: allowMultiEdge,
      allowSelfLoop: allowSelfLoop,
      verticesKey: verticesKey,
      edgesKey: edgesKey,
      vertexIdKey: vertexIdKey,
      vertexWeightKey: vertexWeightKey,
      edgeIdKey: edgeIdKey,
      sourceKey: sourceKey,
      targetKey: targetKey,
      edgeWeightKey: edgeWeightKey,
      edgeDirectedKey: edgeDirectedKey,
    );
  }

  if (raw is List) {
    return graphFromRows<V, E>(
      asGraphDataRows(raw),
      vertexBuilder: vertexBuilder,
      edgeBuilder: edgeBuilder,
      directed: directed,
      allowMultiEdge: allowMultiEdge,
      allowSelfLoop: allowSelfLoop,
      vertexIdKey: vertexIdKey,
      vertexWeightKey: vertexWeightKey,
      edgeIdKey: edgeIdKey,
      sourceKey: sourceKey,
      targetKey: targetKey,
      edgeWeightKey: edgeWeightKey,
      edgeDirectedKey: edgeDirectedKey,
    );
  }

  throw FormatException('Graph json must be a map or list');
}

Graph<V, E> graphFromJson<V, E>(
  String jsonData, {
  required GraphVertexBuilder<V> vertexBuilder,
  required GraphEdgeBuilder<E> edgeBuilder,
  bool directed = false,
  bool allowMultiEdge = true,
  bool allowSelfLoop = false,
  String verticesKey = 'nodes',
  String edgesKey = 'links',
  String vertexIdKey = 'id',
  String vertexWeightKey = 'weight',
  String edgeIdKey = 'id',
  String sourceKey = 'source',
  String targetKey = 'target',
  String edgeWeightKey = 'value',
  String edgeDirectedKey = 'directed',
}) {
  if (jsonData.trim().isEmpty) {
    return Graph<V, E>(
      directed: directed,
      allowMultiEdge: allowMultiEdge,
      allowSelfLoop: allowSelfLoop,
    );
  }

  return _graphFromDecodedJson<V, E>(
    jsonDecode(jsonData),
    vertexBuilder: vertexBuilder,
    edgeBuilder: edgeBuilder,
    directed: directed,
    allowMultiEdge: allowMultiEdge,
    allowSelfLoop: allowSelfLoop,
    verticesKey: verticesKey,
    edgesKey: edgesKey,
    vertexIdKey: vertexIdKey,
    vertexWeightKey: vertexWeightKey,
    edgeIdKey: edgeIdKey,
    sourceKey: sourceKey,
    targetKey: targetKey,
    edgeWeightKey: edgeWeightKey,
    edgeDirectedKey: edgeDirectedKey,
  );
}
