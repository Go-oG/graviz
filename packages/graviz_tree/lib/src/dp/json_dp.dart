import 'dart:async';
import 'dart:convert';

import 'package:graviz/graviz.dart';

import '../../graviz_tree.dart';

class JsonTreeDataProvider<RD> extends TreeDataProvider<RD> {
  final String jsonData;
  final TreeNodeBuilder<RD> builder;
  final String idKey;
  final String parentIdKey;
  final String childrenKey;

  JsonTreeDataProvider(
    this.jsonData, {
    required super.idGetter,
    required this.builder,
    this.idKey = 'id',
    this.parentIdKey = 'parentId',
    this.childrenKey = 'children',
    super.isolateThreshold,
    super.isolateManager,
  });

  static JsonTreeDataProvider<TreeDataMap> map(
    String jsonData, {
    String idKey = 'name',
    String parentIdKey = 'parentId',
    String childrenKey = 'children',
    int isolateThreshold = DataProvider.defaultIsolateThreshold,
    IsolateManager? isolateManager,
  }) {
    return JsonTreeDataProvider<TreeDataMap>(
      jsonData,
      idGetter: mapTreeNodeIdGetter(idKey),
      builder: mapTreeDataBuilder,
      idKey: idKey,
      parentIdKey: parentIdKey,
      childrenKey: childrenKey,
      isolateThreshold: isolateThreshold,
      isolateManager: isolateManager,
    );
  }

  @override
  FutureOr<Tree<RD>> buildTree() {
    if (jsonData.trim().isNotEmpty && shouldUseIsolate(jsonData)) {
      return _buildInBackground(isolateManager ?? IsolateManager.shared);
    }
    return treeFromJson(
      jsonData,
      builder: builder,
      idKey: idKey,
      parentIdKey: parentIdKey,
      childrenKey: childrenKey,
    );
  }

  Future<Tree<RD>> _buildInBackground(IsolateManager manager) async {
    // User builders may capture UI state. Only send the built-in builder to a worker.
    if (identical(builder, mapTreeDataBuilder)) {
      final result = await manager.run(_parseMapTree, (
        jsonData,
        idKey,
        parentIdKey,
        childrenKey,
      ));
      return result as Tree<RD>;
    }
    final raw = await manager.parseJson(jsonData);
    return _fromDecoded(raw, builder, idKey, parentIdKey, childrenKey);
  }
}

Tree<TreeDataMap> _parseMapTree((String, String, String, String) input) =>
    treeFromJson(
      input.$1,
      builder: mapTreeDataBuilder,
      idKey: input.$2,
      parentIdKey: input.$3,
      childrenKey: input.$4,
    );

JsonTreeDataProvider<TreeDataMap> jsonTreeData(
  String jsonData, {
  String idKey = 'name',
  String parentIdKey = 'parentId',
  String childrenKey = 'children',
  int isolateThreshold = DataProvider.defaultIsolateThreshold,
  IsolateManager? isolateManager,
}) {
  return JsonTreeDataProvider.map(
    jsonData,
    isolateManager: isolateManager,
    isolateThreshold: isolateThreshold,
    idKey: idKey,
    parentIdKey: parentIdKey,
    childrenKey: childrenKey,
  );
}

Tree<RD> treeFromJson<RD>(
  String jsonData, {
  required TreeNodeBuilder<RD> builder,
  String idKey = 'id',
  String parentIdKey = 'parentId',
  String childrenKey = 'children',
}) {
  if (jsonData.trim().isEmpty) {
    return Tree<RD>();
  }

  return _fromDecoded(
    jsonDecode(jsonData),
    builder,
    idKey,
    parentIdKey,
    childrenKey,
  );
}

Tree<RD> _fromDecoded<RD>(
  Object? raw,
  TreeNodeBuilder<RD> builder,
  String idKey,
  String parentIdKey,
  String childrenKey,
) {
  if (raw is Map) {
    return treeFromNestedMap(
      asDataMap(raw),
      builder: builder,
      childrenKey: childrenKey,
    );
  }

  if (raw is List) {
    final rows = _asDataRows(raw);
    if (_looksLikeNestedRows(
      rows,
      childrenKey: childrenKey,
      parentIdKey: parentIdKey,
    )) {
      return treeFromNestedMap(
        _singleNestedRoot(rows),
        builder: builder,
        childrenKey: childrenKey,
      );
    }
    return treeFromRows(
      rows,
      builder: builder,
      idKey: idKey,
      parentIdKey: parentIdKey,
    );
  }

  return treeFromRows(
    _asDataRows(raw),
    builder: builder,
    idKey: idKey,
    parentIdKey: parentIdKey,
  );
}

bool _looksLikeNestedRows(
  List<TreeDataMap> rows, {
  required String childrenKey,
  required String parentIdKey,
}) {
  return rows.any((row) => row.containsKey(childrenKey)) &&
      !rows.any((row) => row.containsKey(parentIdKey));
}

TreeDataMap _singleNestedRoot(List<TreeDataMap> rows) {
  if (rows.length != 1) {
    throw FormatException('Nested tree json must contain one root');
  }
  return rows.first;
}

List<TreeDataMap> _asDataRows(Object? raw) {
  if (raw is! List) {
    return [asDataMap(raw)];
  }
  return raw.map(asDataMap).toList();
}
