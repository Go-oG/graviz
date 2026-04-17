import 'package:graviz/graviz.dart';

import 'common.dart';
import 'data_provider.dart';

class CSVGraphDataProvider<V, E> extends GraphDataProvider<V, E> {
  final String csvData;
  final GraphVertexBuilder<V> vertexBuilder;
  final GraphEdgeBuilder<E> edgeBuilder;
  final String delimiter;
  final bool trim;
  final bool skipEmptyLine;
  final bool directed;
  final bool allowMultiEdge;
  final bool allowSelfLoop;
  final String vertexIdKey;
  final String vertexWeightKey;
  final String edgeIdKey;
  final String sourceKey;
  final String targetKey;
  final String edgeWeightKey;
  final String edgeDirectedKey;

  CSVGraphDataProvider(
    this.csvData, {
    required this.vertexBuilder,
    required this.edgeBuilder,
    this.delimiter = ',',
    this.trim = true,
    this.skipEmptyLine = true,
    super.isolateThreshold,
    super.isolateManager,
    this.directed = false,
    this.allowMultiEdge = true,
    this.allowSelfLoop = false,
    this.vertexIdKey = 'id',
    this.vertexWeightKey = 'weight',
    this.edgeIdKey = 'id',
    this.sourceKey = 'source',
    this.targetKey = 'target',
    this.edgeWeightKey = 'value',
    this.edgeDirectedKey = 'directed',
  });

  static CSVGraphDataProvider<GraphDataMap, GraphDataMap> map(
    String csvData, {
    String delimiter = ',',
    bool trim = true,
    bool skipEmptyLine = true,
    int isolateThreshold = 512 * 1024,
    IsolateManager? isolateManager,
    bool directed = false,
    bool allowMultiEdge = true,
    bool allowSelfLoop = false,
    String vertexIdKey = 'id',
    String vertexWeightKey = 'weight',
    String edgeIdKey = 'id',
    String sourceKey = 'source',
    String targetKey = 'target',
    String edgeWeightKey = 'value',
    String edgeDirectedKey = 'directed',
  }) {
    return CSVGraphDataProvider<GraphDataMap, GraphDataMap>(
      csvData,
      vertexBuilder: mapGraphDataBuilder,
      edgeBuilder: mapGraphDataBuilder,
      delimiter: delimiter,
      trim: trim,
      skipEmptyLine: skipEmptyLine,
      isolateThreshold: isolateThreshold,
      isolateManager: isolateManager,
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

  @override
  Future<Graph<V, E>> buildGraph() {
    return graphFromCsv<V, E>(
      csvData,
      vertexBuilder: vertexBuilder,
      edgeBuilder: edgeBuilder,
      delimiter: delimiter,
      trim: trim,
      skipEmptyLine: skipEmptyLine,
      isolateThreshold: isolateThreshold,
      isolateManager: isolateManager,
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
}

CSVGraphDataProvider<GraphDataMap, GraphDataMap> csvGraphData(
  String csvData, {
  String delimiter = ',',
  bool trim = true,
  bool skipEmptyLine = true,
  int isolateThreshold = 512 * 1024,
  IsolateManager? isolateManager,
  bool directed = false,
  bool allowMultiEdge = true,
  bool allowSelfLoop = false,
  String vertexIdKey = 'id',
  String vertexWeightKey = 'weight',
  String edgeIdKey = 'id',
  String sourceKey = 'source',
  String targetKey = 'target',
  String edgeWeightKey = 'value',
  String edgeDirectedKey = 'directed',
}) {
  return CSVGraphDataProvider.map(
    csvData,
    delimiter: delimiter,
    trim: trim,
    skipEmptyLine: skipEmptyLine,
    isolateThreshold: isolateThreshold,
    isolateManager: isolateManager,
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

CSVGraphDataProvider<GraphDataMap, GraphDataMap> csvGraphDataProvider(
  String csvData, {
  String delimiter = ',',
  bool trim = true,
  bool skipEmptyLine = true,
  int isolateThreshold = 512 * 1024,
  IsolateManager? isolateManager,
  bool directed = false,
  bool allowMultiEdge = true,
  bool allowSelfLoop = false,
  String vertexIdKey = 'id',
  String vertexWeightKey = 'weight',
  String edgeIdKey = 'id',
  String sourceKey = 'source',
  String targetKey = 'target',
  String edgeWeightKey = 'value',
  String edgeDirectedKey = 'directed',
}) {
  return csvGraphData(
    csvData,
    delimiter: delimiter,
    trim: trim,
    skipEmptyLine: skipEmptyLine,
    isolateThreshold: isolateThreshold,
    isolateManager: isolateManager,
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

Future<Graph<V, E>> graphFromCsv<V, E>(
  String csvData, {
  required GraphVertexBuilder<V> vertexBuilder,
  required GraphEdgeBuilder<E> edgeBuilder,
  String delimiter = ',',
  bool trim = true,
  bool skipEmptyLine = true,
  int isolateThreshold = 512 * 1024,
  IsolateManager? isolateManager,
  bool directed = false,
  bool allowMultiEdge = true,
  bool allowSelfLoop = false,
  String vertexIdKey = 'id',
  String vertexWeightKey = 'weight',
  String edgeIdKey = 'id',
  String sourceKey = 'source',
  String targetKey = 'target',
  String edgeWeightKey = 'value',
  String edgeDirectedKey = 'directed',
}) async {
  final provider = CSVDataProvider(
    csvData,
    delimiter: delimiter,
    trim: trim,
    skipEmptyLine: skipEmptyLine,
    isolateThreshold: isolateThreshold,
    isolateManager: isolateManager,
  );
  try {
    await provider.init();
    return graphFromRows<V, E>(
      provider.value,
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
  } finally {
    provider.dispose();
  }
}
