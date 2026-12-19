import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

///环形分布
class TreeRadialLayout<D> extends RectTreeLayout<D> {
  final Angle rotateAngle;
  final Angle sweepAngle;
  final bool clockwise;
  final bool useTidy;

  ///只在 [useTidy]为true时使用
  final Fun3<TreeNode<D>, TreeNode<D>, double>? splitFun;

  late final _tidy = TidyTreeLayout<D>.uniform(
    fitMode: TreeFitMode.none,
    nodeGap: 1,
    levelGap: 1,
    splitFun: splitFun,
  );
  late final _dendrogram = ClusterLayout<D>(
    useCompactGap: true,
    nodeGap: 1,
    levelGap: 1,
    splitFun: splitFun,
  );

  TreeRadialLayout({
    this.rotateAngle = Angle.zero,
    this.sweepAngle = Angle.full,
    this.useTidy = false,
    this.clockwise = true,
    this.splitFun,
    super.lineStyle = const TreeLinkStyle(TreeLink.radialCubic),
    super.nodeGapFun,
    super.levelGapFun,
    super.levelGap,
    super.nodeGap,
    super.nodeSize,
    super.center,
    super.sizeFun,
  });

  @override
  Offset? linkOrigin(
    TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> layout,
  ) {
    final root = layout.layoutRoot;
    return root == null ? null : layout[root].center;
  }

  @override
  void onLayout(
    CoreMarkView view,
    TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> dr,
    ref,
  ) {
    final center = resolveCenter(view.size);
    final root = dr.layoutRoot;
    if (root == null) return syncLineEdges(dr);
    final maxSideByDepth = <double>[];
    var maxH = 0.0;
    final stack = <TreeNode<D>>[root];
    while (stack.isNotEmpty) {
      final n = stack.removeLast();
      final attr = dr[n];
      final aw = attr.width.abs();
      final ah = attr.height.abs();
      final side = aw > ah ? aw : ah;
      final d = n.depth - root.depth;
      if (d == maxSideByDepth.length) {
        maxSideByDepth.add(side);
        if (d > 0) maxH += getLevelGap(d - 1, d);
      } else if (side > maxSideByDepth[d]) {
        maxSideByDepth[d] = side;
      }
      final children = dr.childrenOf(n);
      if (children.isNotEmpty) {
        stack.addAll(children);
      }
    }
    for (var i = 0; i < maxSideByDepth.length; i++) {
      maxH += maxSideByDepth[i];
    }
    final radius = maxH * 0.5;

    final limited =
        dr.layoutDepthLimit != null ||
        dr.expansionController?.isAllExpanded == false;
    final heights = !useTidy && limited
        ? Map<TreeNode<D>, int>.identity()
        : null;
    if (heights != null) {
      dr.visitVisibleAfter((node) {
        var h = 0;
        for (final child in dr.childrenOf(node)) {
          h = math.max(h, heights[child]! + 1);
        }
        heights[node] = h;
      });
    }
    int compare(TreeNode<D> a, TreeNode<D> b) => heights == null
        ? b.height.compareTo(a.height)
        : heights[b]!.compareTo(heights[a]!);

    final attrs = useTidy
        ? _tidy.layoutNodes(view, dr)
        : _dendrogram.layoutNodes(view, dr, dr.data, 0, sort: compare);

    _projectPolarCoordinates(
      attrs,
      dr,
      root,
      sweepAngle,
      radius,
      center,
      compare,
    );

    final lr = dr[root];
    lr.x = center.dx;
    lr.y = center.dy;
    syncLineEdges(dr);
  }

  void _projectPolarCoordinates(
    List<Rect2LayoutAttr> attrs,
    TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> dr,
    TreeNode<D> root,
    Angle sweepAngle,
    double radius,
    Offset center,
    Comparator<TreeNode<D>> compare,
  ) {
    var minX = double.infinity;
    var maxX = double.negativeInfinity;
    var minY = double.infinity;
    var maxY = double.negativeInfinity;

    for (var i = 0; i < attrs.length; i++) {
      final lr = attrs[i];
      final x = lr.x;
      final y = lr.y;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }

    TreeNode<D> extreme(bool first) {
      var node = root;
      while (true) {
        final children = dr.childrenOf(node);
        if (children.isEmpty) return node;
        final ordered = useTidy || children.length < 2
            ? children
            : (List.of(children)..sort(compare));
        node = first ? ordered.first : ordered.last;
      }
    }

    final firstLeaf = extreme(true);
    final lastLeaf = extreme(false);
    // 为圆周首尾保留分隔距离，避免首尾节点同时落在零度方向
    if (!identical(firstLeaf, lastLeaf)) {
      final split =
          splitFun?.call(firstLeaf, lastLeaf) ??
          (identical(firstLeaf.parent, lastLeaf.parent) ? 1.0 : 2.0);
      final margin = split.isFinite && split > 0 ? split * 0.5 : 0.5;
      minX -= margin;
      maxX += margin;
    }
    final spanX = maxX - minX;
    final spanY = maxY - minY;
    final safeRadius = radius.isFinite && radius > 0 ? radius : 0.0;
    final hasSpanX = spanX.abs() >= 1e-9;
    final hasSpanY = spanY.abs() >= 1e-9;
    final scaleAngle = hasSpanX ? sweepAngle.radians.abs() / spanX : 0.0;
    final scaleRadius = hasSpanY ? safeRadius / spanY : 0.0;
    final rotRad = rotateAngle.radians;
    final ccwBaseRad = rotRad + sweepAngle.radians;
    final cx = center.dx;
    final cy = center.dy;

    if (clockwise) {
      for (var i = 0; i < attrs.length; i++) {
        final lr = attrs[i];
        final theta = rotRad + (hasSpanX ? (lr.x - minX) * scaleAngle : 0.0);
        final r = hasSpanY ? (lr.y - minY) * scaleRadius : 0.0;
        lr.x = cx + r * math.cos(theta);
        lr.y = cy + r * math.sin(theta);
      }
    } else {
      for (var i = 0; i < attrs.length; i++) {
        final lr = attrs[i];
        final theta =
            ccwBaseRad - (hasSpanX ? (lr.x - minX) * scaleAngle : 0.0);
        final r = hasSpanY ? (lr.y - minY) * scaleRadius : 0.0;
        lr.x = cx + r * math.cos(theta);
        lr.y = cy + r * math.sin(theta);
      }
    }
  }

  @override
  bool get canDrillDown => false;

  @override
  bool get supportChildLayout => false;
}
