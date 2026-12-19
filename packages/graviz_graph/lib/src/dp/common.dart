import 'package:graviz/graviz.dart';

typedef GraphDataMap = Map<String, Object?>;
typedef GraphVertexBuilder<V> = V? Function(GraphDataMap row);
typedef GraphEdgeBuilder<E> = E? Function(GraphDataMap row);

GraphDataMap mapGraphDataBuilder(GraphDataMap row) => row;

double mapGraphWeight(GraphDataMap row, [String weightKey = 'value']) {
  final primary = _asDouble(row[weightKey]);
  if (primary != null) return primary;
  if (weightKey == 'weight') return 0;
  return _asDouble(row['weight']) ?? 0;
}

Graph<V, E> graphFromMap<V, E>(
  GraphDataMap data, {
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
  final graphDirected = _asBool(data['directed']) ?? directed;
  final graphAllowMultiEdge = _asBool(data['allowMultiEdge']) ?? allowMultiEdge;
  final graphAllowSelfLoop = _asBool(data['allowSelfLoop']) ?? allowSelfLoop;
  final vertexRows = graphRowsOf(data, verticesKey, const [
    'vertices',
    'nodes',
  ]);
  final edgeRows = graphRowsOf(data, edgesKey, const ['edges', 'links']);

  if (vertexRows != null || edgeRows != null) {
    return graphFromRows<V, E>(
      edgeRows ?? const [],
      vertexRows: vertexRows ?? const [],
      vertexBuilder: vertexBuilder,
      edgeBuilder: edgeBuilder,
      directed: graphDirected,
      allowMultiEdge: graphAllowMultiEdge,
      allowSelfLoop: graphAllowSelfLoop,
      meta: _asMeta(data['meta']),
      vertexIdKey: vertexIdKey,
      vertexWeightKey: vertexWeightKey,
      edgeIdKey: edgeIdKey,
      sourceKey: sourceKey,
      targetKey: targetKey,
      edgeWeightKey: edgeWeightKey,
      edgeDirectedKey: edgeDirectedKey,
    );
  }

  return graphFromRows<V, E>(
    [data],
    vertexBuilder: vertexBuilder,
    edgeBuilder: edgeBuilder,
    directed: graphDirected,
    allowMultiEdge: graphAllowMultiEdge,
    allowSelfLoop: graphAllowSelfLoop,
    vertexIdKey: vertexIdKey,
    vertexWeightKey: vertexWeightKey,
    edgeIdKey: edgeIdKey,
    sourceKey: sourceKey,
    targetKey: targetKey,
    edgeWeightKey: edgeWeightKey,
    edgeDirectedKey: edgeDirectedKey,
  );
}

Graph<GraphDataMap, GraphDataMap> graphFromProviderRows(
  Iterable<GraphDataMap> rows, {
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
  final rowList = rows.toList();
  if (rowList.length == 1 &&
      hasGraphRows(rowList.first, verticesKey, edgesKey)) {
    return graphFromMap<GraphDataMap, GraphDataMap>(
      rowList.first,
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
    );
  }

  return graphFromRows<GraphDataMap, GraphDataMap>(
    rowList,
    vertexBuilder: mapGraphDataBuilder,
    edgeBuilder: mapGraphDataBuilder,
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

Graph<V, E> graphFromRows<V, E>(
  Iterable<GraphDataMap> edgeRows, {
  Iterable<GraphDataMap> vertexRows = const [],
  required GraphVertexBuilder<V> vertexBuilder,
  required GraphEdgeBuilder<E> edgeBuilder,
  bool directed = false,
  bool allowMultiEdge = true,
  bool allowSelfLoop = false,
  Map<String, dynamic>? meta,
  String vertexIdKey = 'id',
  String vertexWeightKey = 'weight',
  String edgeIdKey = 'id',
  String sourceKey = 'source',
  String targetKey = 'target',
  String edgeWeightKey = 'value',
  String edgeDirectedKey = 'directed',
}) {
  final graph = Graph<V, E>(
    directed: directed,
    allowMultiEdge: allowMultiEdge,
    allowSelfLoop: allowSelfLoop,
    meta: meta,
  );

  for (final row in vertexRows) {
    final id = requiredGraphId(row[vertexIdKey], vertexIdKey);
    graph.addVertex(
      id,
      value: vertexBuilder(row),
      weight: mapGraphWeight(row, vertexWeightKey),
    );
  }

  var index = 0;
  for (final row in edgeRows) {
    final source = requiredGraphId(row[sourceKey] ?? row['from'], sourceKey);
    final target = requiredGraphId(row[targetKey] ?? row['to'], targetKey);
    _ensureVertex(graph, source);
    _ensureVertex(graph, target);
    if (source == target && !allowSelfLoop) {
      index++;
      continue;
    }
    final edgeId = _edgeId(row[edgeIdKey], source, target, index, graph);
    graph.addEdge(
      id: edgeId,
      fromVid: source,
      toVid: target,
      weight: mapGraphWeight(row, edgeWeightKey),
      direct: _asBool(row[edgeDirectedKey]),
      value: edgeBuilder(row),
    );
    index++;
  }

  return graph;
}

GraphDataMap asGraphDataMap(Object? raw) {
  if (raw is! Map) {
    throw FormatException('Graph data item must be a map');
  }
  if (raw is Map<String, Object?>) {
    return raw;
  }

  final result = <String, Object?>{};
  for (final entry in raw.entries) {
    final key = entry.key;
    if (key is String) {
      result[key] = entry.value;
    }
  }
  if (result.isEmpty && raw.isNotEmpty) {
    throw FormatException('Graph data item must use string keys');
  }
  return result;
}

String requiredGraphId(Object? value, String key) {
  final id = optionalGraphId(value);
  if (id == null) {
    throw ArgumentError('Graph "$key" can not be empty');
  }
  return id.toString();
}

List<GraphDataMap> asGraphDataRows(Object? raw) {
  if (raw is! List) {
    return [asGraphDataMap(raw)];
  }
  return raw.map(asGraphDataMap).toList();
}

List<GraphDataMap>? graphRowsOf(
  GraphDataMap data,
  String primaryKey,
  List<String> fallbackKeys,
) {
  if (data.containsKey(primaryKey)) {
    return _extractGraphRows(data[primaryKey], primaryKey);
  }
  for (var i = 0; i < fallbackKeys.length; i++) {
    final key = fallbackKeys[i];
    if (key == primaryKey || !data.containsKey(key)) {
      continue;
    }
    return _extractGraphRows(data[key], key);
  }
  return null;
}

List<GraphDataMap> _extractGraphRows(Object? rows, String key) {
  if (rows == null) {
    return const [];
  }
  if (rows is List<GraphDataMap>) {
    return rows;
  }
  if (rows is Iterable && rows is! Map) {
    return [for (final item in rows) asGraphDataMap(item)];
  }
  throw FormatException('Graph "$key" must be a list');
}

bool hasGraphRows(GraphDataMap data, String verticesKey, String edgesKey) {
  return _hasAnyKey(data, [verticesKey, 'vertices', 'nodes']) ||
      _hasAnyKey(data, [edgesKey, 'edges', 'links']);
}

Object? optionalGraphId(Object? value) {
  if (value == null) {
    return null;
  }
  if (value is String && value.trim().isEmpty) {
    return null;
  }
  return value;
}

bool? graphBool(Object? value) => _asBool(value);

bool _hasAnyKey(GraphDataMap data, List<String> keys) {
  return keys.any(data.containsKey);
}

Map<String, dynamic>? _asMeta(Object? raw) {
  if (raw == null) {
    return null;
  }
  if (raw is! Map) {
    throw FormatException('Graph meta must be a map');
  }
  return Map<String, dynamic>.from(raw);
}

String _edgeId(
  Object? raw,
  String source,
  String target,
  int index,
  Graph graph,
) {
  final rawId = optionalGraphId(raw);
  if (rawId != null) {
    return rawId.toString();
  }

  final baseId = '$source-$target';
  if (!graph.hasEdge(baseId)) {
    return baseId;
  }
  return '$baseId-$index';
}

void _ensureVertex<V, E>(Graph<V, E> graph, String id) {
  if (!graph.hasVertex(id)) {
    graph.addVertex(id);
  }
}

bool? _asBool(Object? value) {
  if (value is bool) {
    return value;
  }
  if (value is String) {
    final text = value.trim().toLowerCase();
    if (text == 'true') {
      return true;
    }
    if (text == 'false') {
      return false;
    }
  }
  return null;
}

double? _asDouble(Object? value) {
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
    return double.tryParse(value.trim());
  }
  return null;
}
