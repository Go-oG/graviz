import 'dart:async';

import 'package:flutter/foundation.dart' show internal;
import 'package:graviz/graviz.dart';

import '../../graviz_tree.dart';

typedef TreeNodeBuilder<RD> = RD Function(TreeDataMap row, RD? parent);

TreeDataMap mapTreeDataBuilder(TreeDataMap row, TreeDataMap? parent) => row;

Fun2<TreeNode<TreeDataMap>, String> mapTreeNodeIdGetter([
  String idKey = 'name',
]) {
  return (node) => requiredId(node.data[idKey], idKey);
}

Fun2<TreeNode<TreeDataMap>, double> mapTreeNodeValueGetter([
  String valueKey = 'value',
]) {
  return (node) => mapTreeNodeValue(node, valueKey);
}

double mapTreeNodeValue(
  TreeNode<TreeDataMap> node, [
  String valueKey = 'value',
]) {
  final value = node.data[valueKey];
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
    return double.tryParse(value.trim()) ?? 0;
  }
  return 0;
}

abstract class TreeDataProvider<RD> extends DataProvider<TreeNode<RD>> {
  final Fun2<TreeNode<RD>, String> nodeIdGetter;

  late Tree<RD> tree;
  bool _updatingVisibility = false;
  int _revision = 0;
  int get revision => _revision;

  @override
  void onDataChanged(DataEvent<TreeNode<RD>> event) {
    if (!_updatingVisibility) _revision++;
    super.onDataChanged(event);
  }

  TreeDataProvider({
    required Fun2<TreeNode<RD>, String> idGetter,
    Tree<RD>? tree,
    super.isolateManager,
    super.isolateThreshold,
    super.mergeDuration,
    super.syncEvent,
  }) : nodeIdGetter = idGetter,
       super(idGetter: idGetter) {
    this.tree = tree ?? Tree();
  }

  @override
  Future<List<TreeNode<RD>>> onBuildDataTable() async {
    tree = await buildTree();
    return treeNodes(tree);
  }

  FutureOr<Tree<RD>> buildTree();
}

class ConstTreeDataProvider<RD> extends TreeDataProvider<RD> {
  ConstTreeDataProvider(Tree<RD> tree, {required super.idGetter})
    : super(tree: tree);

  @override
  FutureOr<Tree<RD>> buildTree() => tree;
}

/// Materializes only visible rows for node-link layouts. The full logical tree
/// stays available for selection and for revealing an ancestor chain.
class VisibleTreeDataProvider<D> extends ConstTreeDataProvider<D> {
  final TreeExpansionController<D> expansionController;
  final int? maxVisibleDepth;
  final _drillUsers = Map<TreeDrillController<D>, int>.identity();

  VisibleTreeDataProvider(
    super.tree, {
    required this.expansionController,
    this.maxVisibleDepth,
  }) : assert(maxVisibleDepth == null || maxVisibleDepth >= 0),
       super(idGetter: expansionController.nodeIdGetter) {
    expansionController.addListener(_refresh);
  }

  /// A shared controller should replace the provider's rows only once.
  @internal
  void attachDrillController(TreeDrillController<D> drill) {
    final users = _drillUsers[drill] ?? 0;
    _drillUsers[drill] = users + 1;
    if (users > 0) return;
    drill.addListener(_refresh);
    final root = drill.currentRoot ?? tree.root;
    if (_drillUsers.length > 1 || (isNotEmpty && !identical(this[0], root))) {
      _refresh();
    }
  }

  @internal
  void detachDrillController(TreeDrillController<D> drill) {
    final users = _drillUsers[drill];
    if (users == null) return;
    if (users > 1) {
      _drillUsers[drill] = users - 1;
      return;
    }
    _drillUsers.remove(drill);
    drill.removeListener(_refresh);
    if (_drillUsers.isNotEmpty) _refresh();
  }

  List<TreeNode<D>> _rows() {
    Map<String, TreeNode<D>>? index;
    final expanded = expansionController.resolveFor(tree, (id) {
      index ??= {for (final n in treeNodes(tree)) nodeIdGetter(n): n};
      return index![id];
    });
    final rows = <TreeNode<D>>[];
    final roots = Set<TreeNode<D>>.identity();
    for (final drill in _drillUsers.keys) {
      drill.synchronize(tree, nodeIdGetter, notify: false);
      final root = drill.currentRoot ?? tree.root;
      if (root != null) roots.add(root);
    }
    final treeRoot = tree.root;
    if (roots.isEmpty && treeRoot != null) roots.add(treeRoot);
    final seen = roots.length > 1 ? Set<TreeNode<D>>.identity() : null;
    for (final root in roots) {
      final limit = maxVisibleDepth == null
          ? null
          : root.depth + maxVisibleDepth!;
      final stack = <TreeNode<D>>[root];
      while (stack.isNotEmpty) {
        final node = stack.removeLast();
        if (seen == null || seen.add(node)) rows.add(node);
        if (node.isLeaf ||
            (limit != null && node.depth >= limit) ||
            !expanded(node)) {
          continue;
        }
        for (var i = node.childCount - 1; i >= 0; i--) {
          stack.add(node.childAt(i));
        }
      }
    }
    return rows;
  }

  void _refresh() {
    if (isDisposed) return;
    _updatingVisibility = true;
    try {
      setData(_rows());
    } finally {
      _updatingVisibility = false;
    }
  }

  /// Call after mutating the logical tree in place.
  void refreshTree() => setData(_rows());

  @override
  Future<List<TreeNode<D>>> onBuildDataTable() async => _rows();

  @override
  void dispose() {
    expansionController.removeListener(_refresh);
    for (final drill in _drillUsers.keys) {
      drill.removeListener(_refresh);
    }
    _drillUsers.clear();
    super.dispose();
  }
}
