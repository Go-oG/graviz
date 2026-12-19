import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

abstract class TreeLayout<D, V extends LayoutAttr, E extends LayoutAttr>
    extends StaticHierarchicalLayout<D, V, E> {
  final List<Num> center;

  /// 默认连线样式，可由 [TreeMark.lineStyle] 覆盖。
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
    this.lineStyle = const NormalLineStyle(),
    this.nodeSize = const Size.square(8),
    this.sizeFun,
    this.nodeGap = 8,
    this.nodeGapFun,
    this.levelGap = 40,
    this.levelGapFun,
  });

  Offset resolveCenter(Size size) {
    return Offset(
      center.first.resolve(size.width),
      center.last.resolve(size.height),
    );
  }

  Size getNodeSize(
    TreeNode<D> node, [
    Size defaultSize = const Size.square(8),
  ]) {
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

  bool? get horizontalLinks => null;

  /// 从当前可见根算起，按父节点深度选择连线主轴。
  bool? horizontalLinksAt(int depth) => horizontalLinks;

  Offset? linkOrigin(TreeLayoutRuntime<D, V, LineLayoutAttr> layout) => null;

  @override
  bool get supportExpandCollapse => true;

  void syncLineEdges(TreeLayoutRuntime<D, V, LineLayoutAttr> layout) {
    layout.prepareEdges();
    if (layout.mark is BaseTreeMark &&
        !(layout.mark as BaseTreeMark).drawEdge) {
      return;
    }
    final root = layout.layoutRoot;
    if (root == null) {
      return;
    }

    final origin = linkOrigin(layout);
    final style = layout.mark.lineStyle;
    final stack = <TreeNode<D>>[root];
    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      final children = layout.childrenOf(node);
      if (children.isEmpty) continue;

      final source = layout[node];
      final from = resolveNodeCenter(source);
      final depth = node.depth - root.depth;
      final horizontal = horizontalLinksAt(depth);
      final sourceCircle =
          layout.element(node)?.generateShapeType() is CircleShapeSpec;
      final sourceSize = source is Rect2LayoutAttr ? source.size : Size.zero;
      final elbowLimit =
          style is TreeLinkStyle && style.usesSharedElbow && children.length > 1
          ? _nearestChildSide(
              layout,
              children,
              from,
              style.horizontal ?? horizontal,
            )
          : null;
      final fromX = Normalized(from.dx);
      final fromY = Normalized(from.dy);
      final childMap = layout.ensureEdgeMapFor(node);
      String? fromId;

      for (var i = children.length - 1; i >= 0; i--) {
        final child = children[i];
        stack.add(child);
        final target = layout[child];
        final to = resolveNodeCenter(target);
        final existing = childMap[child];
        final LineLayoutAttr edgeAttr;
        if (existing != null) {
          edgeAttr = existing.attr as LineLayoutAttr;
        } else {
          fromId ??= layout.nodeIdGetter(node);
          edgeAttr = layout.edgeOfWithParent(node, child, childMap, fromId);
        }
        if (edgeAttr is TreeEdgeLayoutAttr) {
          edgeAttr
            ..horizontal = horizontal
            ..elbowLimit = elbowLimit
            ..radialOrigin = origin
            ..depth = depth
            ..sourceIsCircle = sourceCircle
            ..targetIsCircle =
                layout.element(child)?.generateShapeType() is CircleShapeSpec
            ..sourceSize = sourceSize
            ..targetSize = target is Rect2LayoutAttr ? target.size : Size.zero;
        }
        edgeAttr
          ..startX = fromX
          ..startY = fromY
          ..endX = Normalized(to.dx)
          ..endY = Normalized(to.dy);
      }
    }
  }

  // Keep the shared crossbar in the free space before the nearest child.
  // This also works after fitting, with levelAlign.center/end and reversed axes.
  double? _nearestChildSide(
    TreeLayoutRuntime<D, V, LineLayoutAttr> layout,
    List<TreeNode<D>> children,
    Offset from,
    bool? horizontal,
  ) {
    if (horizontal == null) return null;
    var nearest = double.infinity;
    for (final child in children) {
      final attr = layout[child];
      if (attr is! Rect2LayoutAttr) return null;
      final distance = horizontal
          ? (attr.x - from.dx).abs()
          : (attr.y - from.dy).abs();
      final gap = distance - (horizontal ? attr.width : attr.height) * 0.5;
      if (gap <= 0) return null;
      if (gap < nearest) nearest = gap;
    }
    return nearest;
  }
}

abstract class RectTreeLayout<D>
    extends TreeLayout<D, Rect2LayoutAttr, LineLayoutAttr> {
  RectTreeLayout({
    super.center,
    super.lineStyle,
    super.nodeSize,
    super.sizeFun,
    super.nodeGap = 8,
    super.nodeGapFun,
    super.levelGap = 40,
    super.levelGapFun,
  });

  void resetNodeSizes(
    TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> runtime,
  ) {
    final root = runtime.layoutRoot;
    if (root == null) return;
    final customSizeFun = sizeFun;
    final fixedSize = nodeSize ?? const Size.square(8);
    final stack = <TreeNode<D>>[root];
    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      final size = customSizeFun != null ? customSizeFun(node) : fixedSize;
      runtime[node]
        ..width = size.width
        ..height = size.height;
      final children = runtime.childrenOf(node);
      if (children.isEmpty) continue;
      for (var i = children.length - 1; i >= 0; i--) {
        stack.add(children[i]);
      }
    }
  }

  @override
  Offset resolveNodeCenter(Rect2LayoutAttr attr) => attr.center;

  @override
  LineLayoutAttr generateEdgeAttr(TreeNode<D> from, TreeNode<D> to) =>
      createEdgeAttr();

  @override
  Rect2LayoutAttr generateNodeAttr(TreeNode<D> node) {
    final size = getNodeSize(node);
    return Rect2LayoutAttr(width: size.width, height: size.height);
  }

  @override
  bool get isDynamicLayout => false;
}
