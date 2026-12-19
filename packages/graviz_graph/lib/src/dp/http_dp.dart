import 'package:graviz/graviz.dart';

import 'common.dart';
import 'data_provider.dart';

class GraphHttpDataProvider
    extends GraphDataProvider<GraphDataMap, GraphDataMap> {
  final String url;
  final bool? useJson;
  final Map<String, String> headers;
  final String delimiter;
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

  GraphHttpDataProvider(
    this.url, {
    this.useJson,
    this.headers = const {},
    this.delimiter = ',',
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
    super.transform,
  });

  @override
  Future<Graph<GraphDataMap, GraphDataMap>> buildGraph() {
    return graphFromUrl(
      url,
      useJson: useJson,
      headers: headers,
      delimiter: delimiter,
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

GraphHttpDataProvider graphUrlData(
  String url, {
  bool? useJson,
  Map<String, String> headers = const {},
  String delimiter = ',',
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
  return GraphHttpDataProvider(
    url,
    useJson: useJson,
    headers: headers,
    delimiter: delimiter,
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

GraphHttpDataProvider graphHttpData(
  String url, {
  bool? useJson,
  Map<String, String> headers = const {},
  String delimiter = ',',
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
  return graphUrlData(
    url,
    useJson: useJson,
    headers: headers,
    delimiter: delimiter,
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

Future<Graph<GraphDataMap, GraphDataMap>> graphFromUrl(
  String url, {
  bool? useJson,
  Map<String, String> headers = const {},
  String delimiter = ',',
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
}) async {
  final provider = HttpDataProvider.map(
    url: url,
    useJson: useJson,
    delimiter: delimiter,
    header: headers,
  );
  try {
    await provider.init();
    return graphFromProviderRows(
      provider.value,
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
  } finally {
    provider.dispose();
  }
}
