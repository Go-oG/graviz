import 'dart:collection';

import 'package:graviz/graviz.dart';

enum TreeHitStrategy { topmost, deepest, directChild }

enum TreeSelectionScope { node, subtree, leaves }

enum TreeRelationScope { ancestors, descendants, siblings }

enum TreeLeafDrillBehavior { ignore, parent }

/// 返回选择范围内的数据节点，包含范围根节点
Iterable<TreeNode<D>> treeSelectionNodes<D>(
  TreeNode<D> root,
  TreeSelectionScope scope,
) sync* {
  if (scope == TreeSelectionScope.node) {
    yield root;
    return;
  }
  final stack = <TreeNode<D>>[root];
  while (stack.isNotEmpty) {
    final node = stack.removeLast();
    if (scope == TreeSelectionScope.subtree || node.isLeaf) yield node;
    stack.addAll(node.children.reversed);
  }
}

/// 路径按起点到终点排列，不同树中的节点没有路径
List<TreeNode<D>> treeNodePath<D>(TreeNode<D> start, TreeNode<D> end) {
  if (start.tree == null || !identical(start.tree, end.tree)) return [];
  final ancestors = <TreeNode<D>>[start, ...start.ancestors];
  final indices = HashMap<TreeNode<D>, int>.identity();
  for (var i = 0; i < ancestors.length; i++) {
    indices[ancestors[i]] = i;
  }
  final down = <TreeNode<D>>[];
  TreeNode<D>? current = end;
  while (current != null) {
    final index = indices[current];
    if (index != null) return [...ancestors.take(index + 1), ...down.reversed];
    down.add(current);
    current = current.parent;
  }
  return [];
}
