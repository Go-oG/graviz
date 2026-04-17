import 'dart:async';

import 'package:graviz/graviz.dart';

import '../../graviz_tree.dart';

typedef TreeNodeBuilder<RD> = RD Function(TreeDataMap row, RD? parent);

TreeDataMap mapTreeDataBuilder(TreeDataMap row, TreeDataMap? parent) => row;

Fun2<TreeNode<TreeDataMap>, String> mapTreeNodeIdGetter([String idKey = 'name']) {
  return (node) => requiredId(node.data[idKey], idKey);
}

Fun2<TreeNode<TreeDataMap>, double> mapTreeNodeValueGetter([String valueKey = 'value']) {
  return (node) => mapTreeNodeValue(node, valueKey);
}

double mapTreeNodeValue(TreeNode<TreeDataMap> node, [String valueKey = 'value']) {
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
  ConstTreeDataProvider(Tree<RD> tree, {required super.idGetter}) : super(tree: tree);

  @override
  FutureOr<Tree<RD>> buildTree() => tree;
}
