import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../../data/flare2.dart';
import '../../data/model.dart';

export '../../data/model.dart' show TreeItem;

const depthStyles = [
  PaintStyle(fillColor: Color(0xFFEAF1FF), strokeColor: Color(0xFF45699B), strokeWidth: 1.8),
  PaintStyle(fillColor: Color(0xFFE8F7F1), strokeColor: Color(0xFF3E8B6D), strokeWidth: 1.4),
  PaintStyle(fillColor: Color(0xFFFFF4D7), strokeColor: Color(0xFFB98218), strokeWidth: 1.2),
  PaintStyle(fillColor: Color(0xFFFFE8E2), strokeColor: Color(0xFFC45F43), strokeWidth: 1),
  PaintStyle(fillColor: Color(0xFFF0E9FF), strokeColor: Color(0xFF7752B8), strokeWidth: 0.8),
];

PaintStyle depthStyle(TreeNode<TreeItem> node, int depth) {
  return depthStyles[depth % depthStyles.length];
}

Encoder<TreeNode<TreeItem>> nodeStyleEncoder() {
  return Encoder.of(
    dim: Dim.style,
    fieldName: '',
    accessor: (node, _) => PaintStyle.fill(fillColor: RandomUtil.randomColor()),
  );
}

Encoder<TreeNode<TreeItem>> depthStyleEncoder() {
  return TreeMapMark.depthStyleEncoder<TreeItem>(depthStyle);
}

double selfValue(TreeNode<TreeItem> node) => node.data.value ?? 0;

double itemValue(TreeItem item) => item.value ?? 1;

TreeDataProvider<TreeItem> flareTreeProvider({int maxNodes = 60}) {
  return ConstTreeDataProvider(
    buildFlareTree(maxNodes: maxNodes),
    idGetter: (node) => node.data.id,
  );
}

Tree<TreeItem> buildFlareTree({int maxNodes = 60}) {
  final tree = Tree<TreeItem>();
  int count = 0;

  void addNode(Map<String, dynamic> node, [TreeItem? parent]) {
    if (count >= maxNodes) {
      return;
    }
    final name = node['name'] as String;
    final item = TreeItem(
      parent == null ? name : '${parent.id}/$name',
      name,
      value: (node['value'] as num?)?.toDouble(),
    );
    tree.add(parent, item);
    count++;
    final children = node['children'] as List<dynamic>?;
    if (children == null) {
      return;
    }
    for (final child in children) {
      addNode(child as Map<String, dynamic>, item);
      if (count >= maxNodes) {
        return;
      }
    }
  }

  addNode(flare2Data);
  return tree;
}
