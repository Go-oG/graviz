import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

import 'hit_test.dart';
import 'models.dart';

/// 按稳定标识保存选择，分支入口与实际选中节点分别提供只读快照
class TreeSelectionModel<D> extends ChangeNotifier {
  Tree<D> _tree;
  Object? _revision;
  TreeNode<D>? _root;
  final String Function(TreeNode<D>) nodeIdGetter;
  Map<String, TreeNode<D>> _index = {};
  Map<String, TreeSelectionScope> _anchors = {};
  Map<String, TreeNode<D>> _nodes = {};

  Set<String>? _selectedIdsCache;
  Set<TreeNode<D>>? _selectedNodesCache;
  Set<TreeNode<D>>? _selectedRootsCache;

  TreeSelectionModel(Tree<D> tree, {required this.nodeIdGetter})
    : _tree = tree {
    _index = _buildIndex(tree);
    _root = tree.root;
  }

  Tree<D> get tree => _tree;

  Set<String> get selectedIds =>
      _selectedIdsCache ??= Set.unmodifiable(_nodes.keys);

  Set<TreeNode<D>> get selectedNodes =>
      _selectedNodesCache ??= Set.unmodifiable(_nodes.values);

  Set<TreeNode<D>> get selectedRoots => _selectedRootsCache ??=
      Set.unmodifiable(_anchors.keys.map((id) => _index[id]!));

  bool get isEmpty => _nodes.isEmpty;

  bool get isNotEmpty => _nodes.isNotEmpty;

  bool containsNode(TreeNode<D> node) =>
      _nodes.isNotEmpty &&
      identical(node.tree, tree) &&
      _nodes.containsKey(nodeIdGetter(node));

  TreeNode<D>? nodeOf(String id) => _index[id];

  bool replace({
    Iterable<TreeNode<D>> nodes = const [],
    TreeSelectionScope scope = TreeSelectionScope.node,
  }) {
    return _update(_resolve(nodes, scope));
  }

  bool add({
    Iterable<TreeNode<D>> nodes = const [],
    TreeSelectionScope scope = TreeSelectionScope.node,
  }) {
    return _update({..._anchors, ..._resolve(nodes, scope)});
  }

  bool toggle({
    Iterable<TreeNode<D>> nodes = const [],
    TreeSelectionScope scope = TreeSelectionScope.node,
  }) {
    final next = Map<String, TreeSelectionScope>.of(_anchors);
    for (final entry in _resolve(nodes, scope).entries) {
      if (next[entry.key] == entry.value) {
        next.remove(entry.key);
      } else {
        next[entry.key] = entry.value;
      }
    }
    return _update(next);
  }

  bool remove(Iterable<TreeNode<D>> nodes) {
    final next = Map<String, TreeSelectionScope>.of(_anchors);
    for (final node in nodes) {
      if (identical(node.tree, tree)) next.remove(nodeIdGetter(node));
    }
    return _update(next);
  }

  bool selectHit(
    TreeNodeHitResult<D> hit, {
    TreeSelectionScope scope = TreeSelectionScope.node,
    bool additive = false,
  }) {
    if (!hit.isCurrent || !identical(hit.runtime.data, tree)) return false;
    return additive
        ? add(nodes: [hit.node], scope: scope)
        : replace(nodes: [hit.node], scope: scope);
  }

  bool clear() => _update({});

  /// 数据替换后保留仍然存在的标识，并重新解析分支选择
  /// For same-size in-place edits, supply a new revision or call synchronize().
  bool bindTree(Tree<D> tree, {Object? revision}) {
    if (identical(tree, _tree) &&
        identical(_root, tree.root) &&
        tree.childrenCount == _index.length &&
        revision == _revision) {
      return false;
    }
    final index = _buildIndex(tree);
    _tree = tree;
    _root = tree.root;
    _revision = revision;
    _index = index;
    _selectedRootsCache = null;
    return _synchronizeSelection();
  }

  bool synchronize() {
    _index = _buildIndex(tree);
    _root = tree.root;
    _selectedRootsCache = null;
    return _synchronizeSelection();
  }

  bool _synchronizeSelection() {
    return _update({
      for (final entry in _anchors.entries)
        if (_index.containsKey(entry.key)) entry.key: entry.value,
    });
  }

  Map<String, TreeNode<D>> _buildIndex(Tree<D> source) {
    final index = <String, TreeNode<D>>{};
    final root = source.root;
    if (root == null) return index;
    final stack = <TreeNode<D>>[root];
    final idGetter = nodeIdGetter;
    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      final id = idGetter(node);
      if (index.containsKey(id)) {
        throw ArgumentError.value(id, 'nodeIdGetter', '节点标识不能重复');
      }
      index[id] = node;
      final children = node.children;
      for (var i = children.length - 1; i >= 0; i--) {
        stack.add(children[i]);
      }
    }
    return index;
  }

  Map<String, TreeSelectionScope> _resolve(
    Iterable<TreeNode<D>> nodes,
    TreeSelectionScope scope,
  ) {
    final result = <String, TreeSelectionScope>{};
    for (final node in nodes) {
      final id = nodeIdGetter(node);
      if (!identical(node.tree, tree) || !_index.containsKey(id)) {
        throw ArgumentError.value(node, 'nodes', '节点不属于当前树');
      }
      result[id] = scope;
    }
    return result;
  }

  bool _update(Map<String, TreeSelectionScope> anchors) {
    final nodes = <String, TreeNode<D>>{};
    for (final entry in anchors.entries) {
      final root = _index[entry.key];
      if (root == null) continue;
      final scope = entry.value;
      if (scope == TreeSelectionScope.node) {
        nodes[entry.key] = root;
      } else {
        final stack = <TreeNode<D>>[root];
        final isSubtree = scope == TreeSelectionScope.subtree;
        while (stack.isNotEmpty) {
          final node = stack.removeLast();
          final children = node.children;
          if (isSubtree || children.isEmpty) {
            nodes[nodeIdGetter(node)] = node;
          }
          for (var i = children.length - 1; i >= 0; i--) {
            stack.add(children[i]);
          }
        }
      }
    }
    var same = mapEquals(_anchors, anchors) && _nodes.length == nodes.length;
    if (same) {
      for (final entry in _nodes.entries) {
        if (!identical(nodes[entry.key], entry.value)) {
          same = false;
          break;
        }
      }
    }
    if (same) {
      return false;
    }
    _anchors = anchors;
    _nodes = nodes;
    _selectedIdsCache = null;
    _selectedNodesCache = null;
    _selectedRootsCache = null;
    notifyListeners();
    return true;
  }
}
