import 'package:graviz/graviz.dart';

import '../graviz_tree.dart';

typedef TreeDataMap = Map<String, Object?>;

List<TreeNode<RD>> treeNodes<RD>(Tree<RD> tree) {
  final root = tree.root;
  if (root == null) return <TreeNode<RD>>[];
  final resultList = <TreeNode<RD>>[];
  final stack = <TreeNode<RD>>[root];
  while (stack.isNotEmpty) {
    final node = stack.removeLast();
    resultList.add(node);
    final children = node.children;
    for (var i = children.length - 1; i >= 0; i--) {
      stack.add(children[i]);
    }
  }
  return resultList;
}

Tree<T> treeFromMap<T>(
  Map<String, dynamic> json, {
  required Fun4<String, double?, T?, T> builder,
  String nameKey = "name",
  String valueKey = "value",
  String childrenKey = "children",
}) {
  final tree = Tree<T>();
  final objStack = <Map<String, dynamic>>[json];
  final parentStack = <T?>[null];

  while (objStack.isNotEmpty) {
    final obj = objStack.removeLast();
    final parent = parentStack.removeLast();
    final name = obj[nameKey] as String;
    final selfValue = obj[valueKey] as num?;
    final item = builder(name, selfValue?.toDouble(), parent);
    tree.add(parent, item);
    final children = obj[childrenKey] as List<dynamic>?;
    if (children != null && children.isNotEmpty) {
      for (var i = children.length - 1; i >= 0; i--) {
        objStack.add(children[i] as Map<String, dynamic>);
        parentStack.add(item);
      }
    }
  }
  return tree;
}

Tree<RD> treeFromRows<RD>(
  Iterable<Map<String, Object?>> rows, {
  required TreeNodeBuilder<RD> builder,
  String idKey = 'id',
  String parentIdKey = 'parentId',
}) {
  final rowList = rows is List<Map<String, Object?>>
      ? rows
      : rows.toList(growable: false);
  final count = rowList.length;
  if (count == 0) {
    return Tree<RD>();
  }

  final ids = List<String>.filled(count, '');
  final rowById = <String, int>{};
  for (var i = 0; i < count; i++) {
    final id = requiredId(rowList[i][idKey], idKey);
    if (rowById.containsKey(id)) {
      throw StateError('Duplicate tree node id: $id');
    }
    ids[i] = id;
    rowById[id] = i;
  }

  final childrenByParentId = <String, List<int>>{};
  final roots = <int>[];
  for (var i = 0; i < count; i++) {
    final parentId = _optionalId(rowList[i][parentIdKey]);
    if (parentId == null) {
      roots.add(i);
      continue;
    }

    if (!rowById.containsKey(parentId)) {
      throw StateError('Parent node not found: $parentId');
    }
    (childrenByParentId[parentId] ??= <int>[]).add(i);
  }

  if (roots.length != 1) {
    throw StateError(
      'Tree data must contain exactly one root, found ${roots.length}',
    );
  }

  final tree = Tree<RD>();
  final visited = <String>{};
  final idxStack = <int>[roots.first];
  final parentStack = <RD?>[null];

  while (idxStack.isNotEmpty) {
    final idx = idxStack.removeLast();
    final parent = parentStack.removeLast();
    final id = ids[idx];
    if (!visited.add(id)) {
      throw StateError('Cycle detected at tree node: $id');
    }
    final item = builder(rowList[idx], parent);
    tree.add(parent, item);

    final children = childrenByParentId[id];
    if (children != null) {
      for (var i = children.length - 1; i >= 0; i--) {
        idxStack.add(children[i]);
        parentStack.add(item);
      }
    }
  }

  if (visited.length != count) {
    throw StateError(
      'Tree data contains nodes that are not connected to the root',
    );
  }

  return tree;
}

Tree<RD> treeFromNestedMap<RD>(
  Map<String, Object?> data, {
  required TreeNodeBuilder<RD> builder,
  String childrenKey = 'children',
}) {
  final tree = Tree<RD>();
  final rowStack = <Map<String, Object?>>[data];
  final parentStack = <RD?>[null];

  while (rowStack.isNotEmpty) {
    final row = rowStack.removeLast();
    final parent = parentStack.removeLast();
    final item = builder(row, parent);
    tree.add(parent, item);

    final children = row[childrenKey];
    if (children is List) {
      for (var i = children.length - 1; i >= 0; i--) {
        rowStack.add(asDataMap(children[i]));
        parentStack.add(item);
      }
    } else if (children is Iterable) {
      final list = children.toList(growable: false);
      for (var i = list.length - 1; i >= 0; i--) {
        rowStack.add(asDataMap(list[i]));
        parentStack.add(item);
      }
    }
  }
  return tree;
}

TreeDataMap asDataMap(Object? raw) {
  if (raw is Map<String, Object?>) {
    return raw;
  }
  if (raw is! Map) {
    throw FormatException('Tree data item must be a map');
  }

  final result = <String, Object?>{};
  for (final entry in raw.entries) {
    final key = entry.key;
    if (key is String) {
      result[key] = entry.value;
    }
  }
  if (result.isEmpty && raw.isNotEmpty) {
    throw FormatException('Tree data item must use string keys');
  }
  return result;
}

String requiredId(Object? value, String key) {
  final id = _optionalId(value);
  if (id == null) {
    throw ArgumentError('Tree node "$key" can not be empty');
  }
  return id;
}

String? _optionalId(Object? value) {
  if (value == null) {
    return null;
  }
  if (value is String) {
    if (value.isEmpty) return null;
    final first = value.codeUnitAt(0);
    if (first > 0x20 && first < 0x7F) return value;
    if (value.trim().isEmpty) return null;
  }
  return value.toString();
}
