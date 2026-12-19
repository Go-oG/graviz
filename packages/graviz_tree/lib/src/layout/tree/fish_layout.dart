import 'dart:math' as m;
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import 'buchheim.dart';

/// 鱼骨图布局
/// 核心逻辑：
/// 1. Main Spine (主轴): 水平向右延伸，连接 Root 和各个 Ribs (一级分支)。
/// 2. Ribs (分支): 分为 Top (向上生长) 和 Bottom (向下生长) 两组。
/// 3. Subtrees (子树): 每个 Rib 作为一个独立的树，使用 Buchheim (Tidy) 算法计算内部布局。
class TreeFishboneLayout<D> extends RectTreeLayout<D> {
  final _engine = BuchheimEngine<D>();
  final TreeFitMode fitMode;
  final double padding;

  /// 主轴上相邻分支列之间的水平间距
  final double spineGap;

  /// Rib (一级分支点) 距离主轴的垂直距离
  final double ribGap;

  /// Root 节点右侧与第一个 Rib 之间的距离
  final double rootToFirstRibGap;

  /// Rib分组策略：
  /// - true: 交替分配  - 视觉更平衡
  /// - false: 顺序均分 (前半部分 Top, 后半部分 Bottom)
  final bool alternateRibs;

  TreeFishboneLayout({
    this.fitMode = TreeFitMode.contain,
    this.padding = 0,
    this.spineGap = 60,
    this.ribGap = 40,
    this.rootToFirstRibGap = 40,
    this.alternateRibs = true,
    super.nodeGapFun,
    super.levelGapFun,
    super.lineStyle = const TreeLinkStyle(TreeLink.fishbone),
    super.sizeFun,
    super.nodeSize,
    super.levelGap = 40,
    super.nodeGap = 20,
  });

  @override
  bool get horizontalLinks => true;

  @override
  bool horizontalLinksAt(int depth) => depth == 0;

  @override
  void onLayout(
    view,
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

    final (topRibs, bottomRibs) = _splitRibs(dr.childrenOf(root));
    final topMetrics = List<_SubtreeMetrics>.generate(
      topRibs.length,
      (i) => _layoutSubtree(
        dr,
        topRibs[i],
        isTop: true,
        allAttrs: allAttrs,
        customSizeFun: customSizeFun,
        fixedSize: fixedSize,
      ),
      growable: false,
    );
    final bottomMetrics = List<_SubtreeMetrics>.generate(
      bottomRibs.length,
      (i) => _layoutSubtree(
        dr,
        bottomRibs[i],
        isTop: false,
        allAttrs: allAttrs,
        customSizeFun: customSizeFun,
        fixedSize: fixedSize,
      ),
      growable: false,
    );
    var cursorX = (rootLR.width * 0.5) + rootToFirstRibGap;

    final maxCount = m.max(topMetrics.length, bottomMetrics.length);

    for (var i = 0; i < maxCount; i++) {
      final topM = i < topMetrics.length ? topMetrics[i] : null;
      final bottomM = i < bottomMetrics.length ? bottomMetrics[i] : null;
      final leftExtent = m.max(
        topM?.leftExtent ?? 0.0,
        bottomM?.leftExtent ?? 0.0,
      );
      final rightExtent = m.max(
        topM?.rightExtent ?? 0.0,
        bottomM?.rightExtent ?? 0.0,
      );
      final colW = leftExtent + rightExtent;
      final ribAnchorX = cursorX + leftExtent;
      if (topM != null) {
        _applySubtree(metrics: topM, anchorX: ribAnchorX, anchorY: -ribGap);
      }
      if (bottomM != null) {
        _applySubtree(metrics: bottomM, anchorX: ribAnchorX, anchorY: ribGap);
      }
      cursorX += colW + spineGap;
    }

    fitRect2Attrs(
      attrs: allAttrs,
      viewSize: view.size,
      fitMode: fitMode,
      padding: padding,
    );
    syncLineEdges(dr);
  }

  (List<TreeNode<D>>, List<TreeNode<D>>) _splitRibs(
    List<TreeNode<D>> children,
  ) {
    if (children.isEmpty) return (<TreeNode<D>>[], <TreeNode<D>>[]);

    final top = <TreeNode<D>>[];
    final bottom = <TreeNode<D>>[];

    if (alternateRibs) {
      for (var i = 0; i < children.length; i++) {
        if (i.isEven) {
          top.add(children[i]);
        } else {
          bottom.add(children[i]);
        }
      }
    } else {
      final mid = (children.length + 1) ~/ 2;
      top.addAll(children.sublist(0, mid));
      bottom.addAll(children.sublist(mid));
    }
    return (top, bottom);
  }

  _SubtreeMetrics _layoutSubtree(
    TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> dr,
    TreeNode<D> subRoot, {
    required bool isTop,
    required List<Rect2LayoutAttr> allAttrs,
    required Fun2<TreeNode<D>, Size>? customSizeFun,
    required Size fixedSize,
  }) {
    final attrs = _engine.layout(
      dr,
      subRoot,
      prepare: (node, attr) {
        final size = customSizeFun?.call(node) ?? fixedSize;
        attr.width = size.width;
        attr.height = size.height;
      },
      separation: (a, b, u, v) {
        final dist = (u.width + v.width) * 0.5 + m.max(0.0, getNodeGap(a, b));
        return identical(a.parent, b.parent) ? dist : dist * 1.1;
      },
    );
    allAttrs.addAll(attrs);
    final offsets = <double>[0];
    final origin = attrs.first.x;
    var left = 0.0;
    var right = 0.0;
    for (final attr in attrs) {
      final depth = attr.y.toInt();
      if (depth == offsets.length) {
        offsets.add(offsets.last + m.max(0.0, getLevelGap(depth - 1, depth)));
      }
      attr.x -= origin;
      attr.y = isTop ? -offsets[depth] : offsets[depth];
      left = m.max(left, -attr.left);
      right = m.max(right, attr.right);
    }
    return _SubtreeMetrics(attrs, left, right);
  }

  void _applySubtree({
    required _SubtreeMetrics metrics,
    required double anchorX,
    required double anchorY,
  }) {
    for (final attr in metrics.attrs) {
      attr.x += anchorX;
      attr.y += anchorY;
    }
  }

  @override
  bool get supportChildLayout => false;

  @override
  bool get canDrillDown => false;
}

final class _SubtreeMetrics {
  final List<Rect2LayoutAttr> attrs;
  final double leftExtent;
  final double rightExtent;

  _SubtreeMetrics(this.attrs, this.leftExtent, this.rightExtent);
}
