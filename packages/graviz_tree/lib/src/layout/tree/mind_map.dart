import 'dart:math' as m;
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import 'balance.dart';
import 'buchheim.dart';

/// 思维导图左右平衡的权重依据
enum MindMapBalanceMode {
  /// 子树节点总数
  nodeCount,

  /// 子树叶子总数
  leafCount,

  /// 仅看第一层子节点数（更快，但不够均衡）
  childCount,
}

/// 思维导图布局
class TreeMindMapLayout<D> extends RectTreeLayout<D> {
  final _engine = BuchheimEngine<D>();
  final TreeFitMode fitMode;
  final double padding;
  final MindMapBalanceMode balanceMode;
  final bool keepOrder;

  TreeMindMapLayout({
    this.fitMode = TreeFitMode.contain,
    this.padding = 0,
    this.balanceMode = MindMapBalanceMode.nodeCount,
    this.keepOrder = true,
    super.nodeGapFun,
    super.levelGapFun,
    super.lineStyle = const TreeLinkStyle(
      TreeLink.cubic,
      anchor: EdgeAnchorMode.directionSide,
      curvature: 0.55,
    ),
    super.sizeFun,
    super.nodeSize,
    super.levelGap = 50,
    super.nodeGap = 10,
  });

  @override
  bool get horizontalLinks => true;

  @override
  void onLayout(
    CoreMarkView view,
    TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> dr,
    _,
  ) {
    final root = dr.layoutRoot;
    if (root == null) return syncLineEdges(dr);

    final customSizeFun = sizeFun;
    final fixedSize = nodeSize ?? const Size.square(8);
    final rootSize = customSizeFun != null ? customSizeFun(root) : fixedSize;
    final rootLR = dr[root]
      ..width = rootSize.width
      ..height = rootSize.height
      ..x = 0.0
      ..y = 0.0;

    final allAttrs = <Rect2LayoutAttr>[rootLR];
    if (root.childCount == 0) {
      fitRect2Attrs(
        attrs: allAttrs,
        viewSize: view.size,
        fitMode: fitMode,
        padding: padding,
      );
      syncLineEdges(dr);
      return;
    }

    final (left, right) = balanceBranches(
      dr,
      root,
      leafOnly: balanceMode == MindMapBalanceMode.leafCount,
      childCount: balanceMode == MindMapBalanceMode.childCount,
      keepOrder: keepOrder,
    );
    void project(List<TreeNode<D>> branches, int sign) {
      if (branches.isEmpty) return;
      final attrs = _engine.layout(
        dr,
        root,
        branches: branches,
        prepare: (node, attr) {
          if (identical(node, root)) return;
          final size = getNodeSize(node);
          attr.width = size.width;
          attr.height = size.height;
        },
        separation: (a, b, u, v) {
          final gap =
              (u.height + v.height) * 0.5 + m.max(0.0, getNodeGap(a, b));
          return identical(a.parent, b.parent) ? gap : gap * 1.2;
        },
      );
      final origin = rootLR.x;
      rootLR.x = rootLR.y = 0;
      for (var i = 1; i < attrs.length; i++) {
        final attr = attrs[i];
        final parent = attrs[_engine.parentOf(i)];
        final depth = attr.y.toInt();
        final gap = m.max(0.0, getLevelGap(depth - 1, depth));
        attr.y = attr.x - origin;
        attr.x = parent.x + sign * ((parent.width + attr.width) * 0.5 + gap);
        allAttrs.add(attr);
      }
    }

    project(left, -1);
    project(right, 1);
    fitRect2Attrs(
      attrs: allAttrs,
      viewSize: view.size,
      fitMode: fitMode,
      padding: padding,
    );
    syncLineEdges(dr);
  }

  @override
  bool get canDrillDown => false;

  @override
  bool get supportChildLayout => false;
}
