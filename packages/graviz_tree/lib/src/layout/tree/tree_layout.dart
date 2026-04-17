import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

abstract class TreeLayout<D, V extends LayoutAttr, E extends LayoutAttr> extends StaticHierarchicalLayout<D, V, E> {
  final List<Num> center;
  final bool rootInCenter;

  ///连接线的类型(某些布局只支持某些特定类型,将忽略该参数)
  final LineStyle lineStyle;

  ///节点之间的层级间距函数优先级：fun> levelGapSize
  final Size? nodeSize;
  final Fun2<TreeNode<D>, Size>? sizeFun;

  ///节点之间的间距函数
  final double? nodeGap;
  final Fun3<TreeNode<D>, TreeNode<D>, double>? nodeGapFun;

  ///节点之间的层级间距函数优先级：fun> levelGapSize
  final double? levelGap;
  final Fun3<int, int, double>? levelGapFun;

  TreeLayout({
    this.center = const [Num.percent(0.5), Num.percent(0.5)],
    this.rootInCenter = true,
    this.lineStyle = const NormalLineStyle(),
    this.nodeSize = const Size.square(8),
    this.sizeFun,
    this.nodeGap = 8,
    this.nodeGapFun,
    this.levelGap = 40,
    this.levelGapFun,
  });

  Offset resolveCenter(Size size) {
    return Offset(center.first.resolve(size.width), center.last.resolve(size.height));
  }

  bool get optShowNode => true;

  Size getNodeSize(TreeNode<D> node, [Size defaultSize = const Size.square(8)]) {
    if (sizeFun != null) {
      return sizeFun!.call(node);
    }
    if (nodeSize != null) {
      return nodeSize!;
    }
    return defaultSize;
  }

  ///========普通函数=============
  double getNodeGap(TreeNode<D> node1, TreeNode<D> node2) {
    final v = nodeGapFun?.call(node1, node2) ?? nodeGap;
    if (v != null) {
      return v;
    }
    return 8;
  }

  double getLevelGap(int parentLevel, int nodeLevel) {
    if (levelGapFun != null) {
      return levelGapFun!.call(parentLevel, nodeLevel).toDouble();
    }
    if (levelGap != null) {
      return levelGap!.toDouble();
    }
    return 24;
  }

  TreeEdgeLayoutAttr createEdgeAttr() {
    return TreeEdgeLayoutAttr(treeLineStyle: lineStyle);
  }

  Offset resolveNodeCenter(V attr);

  void syncLineEdges(TreeLayoutRuntime<D, V, LineLayoutAttr> layout) {
    final root = layout.data.root;
    if (root == null) {
      return;
    }

    final stack = <TreeNode<D>>[root];
    final exp = layout.expansionController;
    final checkExpand = exp != null && !exp.isAllExpanded;
    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      final children = node.children;
      if (children.isEmpty) continue;
      if (checkExpand && !exp.isExpanded(node)) continue;

      final from = resolveNodeCenter(layout[node]);
      final fromX = Normalized(from.dx);
      final fromY = Normalized(from.dy);
      final childMap = layout.ensureEdgeMapFor(node);
      String? fromId;

      for (var i = children.length - 1; i >= 0; i--) {
        final child = children[i];
        stack.add(child);
        final to = resolveNodeCenter(layout[child]);
        final existing = childMap[child];
        final LineLayoutAttr edgeAttr;
        if (existing != null) {
          edgeAttr = existing.attr as LineLayoutAttr;
        } else {
          fromId ??= layout.nodeIdGetter(node);
          edgeAttr = layout.edgeOfWithParent(node, child, childMap, fromId);
        }
        edgeAttr
          ..startX = fromX
          ..startY = fromY
          ..endX = Normalized(to.dx)
          ..endY = Normalized(to.dy);
      }
    }
  }
}

abstract class RectTreeLayout<D> extends TreeLayout<D, Rect2LayoutAttr, LineLayoutAttr> {
  RectTreeLayout({
    super.center,
    super.rootInCenter,
    super.lineStyle,
    super.nodeSize,
    super.sizeFun,
    super.nodeGap = 8,
    super.nodeGapFun,
    super.levelGap = 40,
    super.levelGapFun,
  });

  void resetNodeSizes(TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> runtime) {
    final root = runtime.data.root;
    if (root == null) return;
    final customSizeFun = sizeFun;
    final fixedSize = nodeSize ?? const Size.square(8);
    final stack = <TreeNode<D>>[root];
    final exp = runtime.expansionController;
    final checkExpand = exp != null && !exp.isAllExpanded;
    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      final size = customSizeFun != null ? customSizeFun(node) : fixedSize;
      runtime[node]
        ..width = size.width
        ..height = size.height;
      final children = node.children;
      if (children.isEmpty) continue;
      if (checkExpand && !exp.isExpanded(node)) continue;
      for (var i = children.length - 1; i >= 0; i--) {
        stack.add(children[i]);
      }
    }
  }

  @override
  void syncLineEdges(TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> layout) {
    final root = layout.data.root;
    if (root == null) return;
    final stack = <TreeNode<D>>[root];
    final exp = layout.expansionController;
    final checkExpand = exp != null && !exp.isAllExpanded;
    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      final children = node.children;
      if (children.isEmpty) continue;
      if (checkExpand && !exp.isExpanded(node)) continue;

      final fromAttr = layout[node];
      final fromX = Normalized(fromAttr.x);
      final fromY = Normalized(fromAttr.y);
      final childMap = layout.ensureEdgeMapFor(node);
      String? fromId;

      for (var i = children.length - 1; i >= 0; i--) {
        final child = children[i];
        stack.add(child);
        final toAttr = layout[child];
        final existing = childMap[child];
        final LineLayoutAttr edgeAttr;
        if (existing != null) {
          edgeAttr = existing.attr as LineLayoutAttr;
        } else {
          fromId ??= layout.nodeIdGetter(node);
          edgeAttr = layout.edgeOfWithParent(node, child, childMap, fromId);
        }
        edgeAttr
          ..startX = fromX
          ..startY = fromY
          ..endX = Normalized(toAttr.x)
          ..endY = Normalized(toAttr.y);
      }
    }
  }

  @override
  Offset resolveNodeCenter(Rect2LayoutAttr attr) => attr.center;

  @override
  LineLayoutAttr generateEdgeAttr(TreeNode<D> from, TreeNode<D> to) => createEdgeAttr();

  @override
  Rect2LayoutAttr generateNodeAttr(TreeNode<D> node) {
    final size = getNodeSize(node);
    return Rect2LayoutAttr(width: size.width, height: size.height);
  }

  @override
  bool get isDynamicLayout => false;
}
