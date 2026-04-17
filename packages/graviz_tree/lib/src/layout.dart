import 'dart:collection';

import 'package:graviz/graviz.dart';

import '../graviz_tree.dart';

abstract class HierarchicalLayout<RD, VL extends LayoutAttr, EL extends LayoutAttr>
    extends MarkLayout<Tree<RD>, TreeNode<RD>, TreeEdge<RD, EL>, TreeLayoutRuntime<RD, VL, EL>> {
  const HierarchicalLayout();

  EL generateEdgeAttr(TreeNode<RD> from, TreeNode<RD> to);

  VL generateNodeAttr(TreeNode<RD> node);

  bool get canDrillDown;

  bool get supportChildLayout => true;

  bool get supportExpandCollapse => false;

  @override
  TreeLayoutRuntime<RD, VL, EL> invert(
    context,
    mark,
    Tree<RD> data,
    List<LeafElement> nodeList,
    TreeLayoutRuntime<RD, VL, EL>? oldDR,
  ) {
    final Map<TreeNode<RD>, LeafElement> nodeMap = LinkedHashMap<TreeNode<RD>, LeafElement>.identity();
    for (final ele in nodeList) {
      final treeNode = ele.datum.origin;
      if (treeNode is! TreeNode<RD>) {
        continue;
      }
      nodeMap[treeNode] = ele;
    }
    return TreeLayoutRuntime.fromOwnedMap(
      context: context,
      mark: mark,
      data: data,
      vertexNodeMap: nodeMap,
      vertexBuilder: generateNodeAttr,
      edgeBuilder: generateEdgeAttr,
      nodeIdGetter: (mark.dataProvider as TreeDataProvider<RD>).nodeIdGetter,
      expansionController: supportExpandCollapse && mark is BaseTreeMark<RD> ? mark.expansionController : null,
    );
  }

  ///该方法用于单独渲染一层时的布局逻辑
  void onLayoutChildren(
    CoreMarkView view,
    TreeLayoutRuntime<RD, VL, EL> dr,
    LayoutCallback ref,
    TreeNode<RD> layoutNode,
    bool useParentSize,
  ) {}
}

abstract class StaticHierarchicalLayout<RD, VL extends LayoutAttr, EL extends LayoutAttr>
    extends HierarchicalLayout<RD, VL, EL>
    with StaticLayoutMixin<Tree<RD>, TreeNode<RD>, TreeEdge<RD, EL>, TreeLayoutRuntime<RD, VL, EL>> {}

abstract class DynamicHierarchicalLayout<TD, RV, VL extends LayoutAttr, EL extends LayoutAttr>
    extends HierarchicalLayout<RV, VL, EL>
    with IterativeLayoutMixin<TD, Tree<RV>, TreeNode<RV>, TreeEdge<RV, EL>, TreeLayoutRuntime<RV, VL, EL>> {
  @override
  final int maxIterations;
  @override
  final Duration? maxLayoutDuration;
  @override
  final Duration maxFrameBudget;
  @override
  final double fpsRatio;

  DynamicHierarchicalLayout({
    this.maxIterations = 300,
    this.fpsRatio = 60.0,
    this.maxFrameBudget = const Duration(milliseconds: 12),
    this.maxLayoutDuration,
  });
}
