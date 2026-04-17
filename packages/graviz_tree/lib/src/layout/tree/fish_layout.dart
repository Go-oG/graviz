import 'dart:math' as m;
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

/// 鱼骨图布局
/// 核心逻辑：
/// 1. Main Spine (主轴): 水平向右延伸，连接 Root 和各个 Ribs (一级分支)。
/// 2. Ribs (分支): 分为 Top (向上生长) 和 Bottom (向下生长) 两组。
/// 3. Subtrees (子树): 每个 Rib 作为一个独立的树，使用 Buchheim (Tidy) 算法计算内部布局。
class TreeFishboneLayout<D> extends RectTreeLayout<D> {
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
    super.lineStyle,
    super.levelGap = 40,
    super.nodeGap = 20,
  });

  @override
  void onLayout(view, TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> dr, _) {
    final tree = dr.data;
    final root = tree.root;
    if (root == null) return;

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
      fitRect2Attrs(attrs: allAttrs, viewSize: view.size, fitMode: fitMode, padding: padding);
      syncLineEdges(dr);
      return;
    }

    final (topRibs, bottomRibs) = _splitRibs(root.children);
    final topMetrics = List<_SubtreeMetrics<D>>.generate(
      topRibs.length,
      (i) => _layoutSubtree(dr, topRibs[i], isTop: true, allAttrs: allAttrs, customSizeFun: customSizeFun, fixedSize: fixedSize),
      growable: false,
    );
    final bottomMetrics = List<_SubtreeMetrics<D>>.generate(
      bottomRibs.length,
      (i) => _layoutSubtree(dr, bottomRibs[i], isTop: false, allAttrs: allAttrs, customSizeFun: customSizeFun, fixedSize: fixedSize),
      growable: false,
    );
    var cursorX = (rootLR.width * 0.5) + rootToFirstRibGap;

    final maxCount = m.max(topMetrics.length, bottomMetrics.length);

    for (var i = 0; i < maxCount; i++) {
      final topM = i < topMetrics.length ? topMetrics[i] : null;
      final bottomM = i < bottomMetrics.length ? bottomMetrics[i] : null;
      final leftExtent = m.max(topM?.leftExtent ?? 0.0, bottomM?.leftExtent ?? 0.0);
      final rightExtent = m.max(topM?.rightExtent ?? 0.0, bottomM?.rightExtent ?? 0.0);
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

    fitRect2Attrs(attrs: allAttrs, viewSize: view.size, fitMode: fitMode, padding: padding);
    syncLineEdges(dr);
  }

  (List<TreeNode<D>>, List<TreeNode<D>>) _splitRibs(List<TreeNode<D>> children) {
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

  _SubtreeMetrics<D> _layoutSubtree(
    TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> dr,
    TreeNode<D> subRoot, {
    required bool isTop,
    required List<Rect2LayoutAttr> allAttrs,
    required Fun2<TreeNode<D>, Size>? customSizeFun,
    required Size fixedSize,
  }) {
    final subNodes = <_FishNode<D>>[];
    final shadowRoot = _buildShadowTree(dr, subRoot, allAttrs, subNodes, customSizeFun, fixedSize);
    _firstWalk(shadowRoot);

    var maxDepth = 0;
    void secondWalk(_FishNode<D> v, double modSum, int depth) {
      v.x = v.prelim + modSum;
      v.depth = depth;
      if (depth > maxDepth) maxDepth = depth;
      final children = v.children;
      if (children.isNotEmpty) {
        final nextMod = modSum + v.modifier;
        final nextDepth = depth + 1;
        for (var i = 0; i < children.length; i++) {
          secondWalk(children[i], nextMod, nextDepth);
        }
      }
    }

    secondWalk(shadowRoot, 0.0, 0);

    final levelOffsets = List<double>.filled(maxDepth + 1, 0.0);
    for (var d = 1; d <= maxDepth; d++) {
      levelOffsets[d] = levelOffsets[d - 1] + _getLevelGapVal(d - 1, d);
    }

    var minX = double.infinity;
    var maxX = double.negativeInfinity;
    var minY = double.infinity;
    var maxY = double.negativeInfinity;
    final rootRelX = shadowRoot.x;

    for (var i = 0; i < subNodes.length; i++) {
      final n = subNodes[i];
      final lr = n.attr;
      final x = n.x;
      final y = levelOffsets[n.depth];
      final hw = lr.width * 0.5;
      final hh = lr.height * 0.5;
      if (x - hw < minX) minX = x - hw;
      if (x + hw > maxX) maxX = x + hw;
      if (y - hh < minY) minY = y - hh;
      if (y + hh > maxY) maxY = y + hh;
    }

    final width = maxX - minX;
    final height = maxY - minY;

    return _SubtreeMetrics<D>(
      nodes: subNodes,
      boundsWidth: width > 0 ? width : shadowRoot.attr.width,
      boundsHeight: height,
      rootRelX: rootRelX,
      leftExtent: rootRelX - minX,
      rightExtent: maxX - rootRelX,
      isTop: isTop,
      levelOffsets: levelOffsets,
    );
  }

  void _applySubtree({
    required _SubtreeMetrics<D> metrics,
    required double anchorX,
    required double anchorY,
  }) {
    final dx = anchorX - metrics.rootRelX;
    final nodes = metrics.nodes;
    final levelOffsets = metrics.levelOffsets;
    if (metrics.isTop) {
      for (var i = 0; i < nodes.length; i++) {
        final n = nodes[i];
        final lr = n.attr;
        lr.x = n.x + dx;
        lr.y = anchorY - levelOffsets[n.depth];
      }
    } else {
      for (var i = 0; i < nodes.length; i++) {
        final n = nodes[i];
        final lr = n.attr;
        lr.x = n.x + dx;
        lr.y = anchorY + levelOffsets[n.depth];
      }
    }
  }

  double _getLevelGapVal(int d1, int d2) {
    final v = getLevelGap(d1, d2);
    return (v.isFinite && v >= 0) ? v : (levelGap ?? 40.0);
  }

  _FishNode<D> _buildShadowTree(
    TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> dr,
    TreeNode<D> subRoot,
    List<Rect2LayoutAttr> allAttrs,
    List<_FishNode<D>> subNodes,
    Fun2<TreeNode<D>, Size>? customSizeFun,
    Size fixedSize,
  ) {
    _FishNode<D> makeNode(TreeNode<D> node, _FishNode<D>? parent, int index) {
      final size = customSizeFun != null ? customSizeFun(node) : fixedSize;
      final attr = dr[node]
        ..width = size.width
        ..height = size.height;
      allAttrs.add(attr);
      final inner = _FishNode<D>(parent: parent, node: node, attr: attr, index: index);
      subNodes.add(inner);
      return inner;
    }

    final rootInner = makeNode(subRoot, null, 0);
    final stack = <_FishNode<D>>[rootInner];
    while (stack.isNotEmpty) {
      final cur = stack.removeLast();
      final rawChildren = cur.node.children;
      final count = rawChildren.length;
      if (count == 0) continue;
      final kids = List<_FishNode<D>>.generate(count, (i) => makeNode(rawChildren[i], cur, i), growable: false);
      cur.children = kids;
      for (var i = count - 1; i >= 0; i--) {
        stack.add(kids[i]);
      }
    }
    return rootInner;
  }

  void _firstWalk(_FishNode<D> v) {
    final children = v.children;
    if (children.isEmpty) {
      final ls = v.leftSibling;
      v.prelim = ls == null ? 0.0 : ls.prelim + _separation(v, ls);
    } else {
      var defaultAncestor = children.first;
      for (var i = 0; i < children.length; i++) {
        final w = children[i];
        _firstWalk(w);
        defaultAncestor = _apportion(w, defaultAncestor);
      }
      _executeShifts(v);

      final midpoint = (children.first.prelim + children.last.prelim) * 0.5;
      final ls = v.leftSibling;
      if (ls != null) {
        v.prelim = ls.prelim + _separation(v, ls);
        v.modifier = v.prelim - midpoint;
      } else {
        v.prelim = midpoint;
      }
    }
  }

  double _separation(_FishNode<D> a, _FishNode<D> b) {
    final rawGap = getNodeGap(a.node, b.node);
    final gap = rawGap > 0.0 ? rawGap : 0.0;
    final dist = (a.attr.width + b.attr.width) * 0.5 + gap;
    return identical(a.node.parent, b.node.parent) ? dist : dist * 1.1;
  }

  _FishNode<D> _apportion(_FishNode<D> v, _FishNode<D> defaultAncestor) {
    final w = v.leftSibling;
    if (w == null) return defaultAncestor;
    var vip = v;
    var vop = v;
    var vim = w;
    var vom = v.parent!.children.first;
    var sip = vip.modifier;
    var sop = vop.modifier;
    var sim = vim.modifier;
    var som = vom.modifier;

    var nextRightVim = _nextRight(vim);
    var nextLeftVip = _nextLeft(vip);
    while (nextRightVim != null && nextLeftVip != null) {
      vim = nextRightVim;
      vip = nextLeftVip;
      vom = _nextLeft(vom)!;
      vop = _nextRight(vop)!;
      vop.ancestor = v;
      final shift = (vim.prelim + sim) - (vip.prelim + sip) + _separation(vim, vip);
      if (shift > 0) {
        final a = identical(vim.ancestor.parent, v.parent) ? vim.ancestor : defaultAncestor;
        _moveSubtree(a, v, shift);
        sip += shift;
        sop += shift;
      }
      sim += vim.modifier;
      sip += vip.modifier;
      som += vom.modifier;
      sop += vop.modifier;

      nextRightVim = _nextRight(vim);
      nextLeftVip = _nextLeft(vip);
    }
    if (nextRightVim != null && _nextRight(vop) == null) {
      vop.thread = nextRightVim;
      vop.modifier += sim - sop;
    }
    if (nextLeftVip != null && _nextLeft(vom) == null) {
      vom.thread = nextLeftVip;
      vom.modifier += sip - som;
      defaultAncestor = v;
    }
    return defaultAncestor;
  }

  void _moveSubtree(_FishNode<D> wm, _FishNode<D> wp, double shift) {
    final subtrees = wp.index - wm.index;
    if (subtrees <= 0) return;
    final change = shift / subtrees;
    wp.change -= change;
    wp.shift += shift;
    wm.change += change;
    wp.prelim += shift;
    wp.modifier += shift;
  }

  void _executeShifts(_FishNode<D> v) {
    var shift = 0.0;
    var change = 0.0;
    final children = v.children;
    for (var i = children.length - 1; i >= 0; i--) {
      final w = children[i];
      w.prelim += shift;
      w.modifier += shift;
      change += w.change;
      shift += w.shift + change;
    }
  }

  _FishNode<D>? _nextLeft(_FishNode<D> v) => v.children.isNotEmpty ? v.children.first : v.thread;

  _FishNode<D>? _nextRight(_FishNode<D> v) => v.children.isNotEmpty ? v.children.last : v.thread;

  @override
  bool get supportChildLayout => false;

  @override
  bool get canDrillDown => false;
}

final class _FishNode<D> {
  final TreeNode<D> node;
  final Rect2LayoutAttr attr;
  final _FishNode<D>? parent;
  final int index;
  List<_FishNode<D>> children = const [];
  late _FishNode<D> ancestor = this;
  _FishNode<D>? thread;

  double prelim = 0.0;
  double modifier = 0.0;
  double change = 0.0;
  double shift = 0.0;
  double x = 0.0;
  int depth = 0;

  _FishNode({required this.parent, required this.node, required this.attr, required this.index});

  _FishNode<D>? get leftSibling {
    final p = parent;
    if (p == null || index <= 0) return null;
    return p.children[index - 1];
  }
}

final class _SubtreeMetrics<D> {
  final List<_FishNode<D>> nodes;
  final double boundsWidth;
  final double boundsHeight;
  final double rootRelX;
  final double leftExtent;
  final double rightExtent;
  final bool isTop;
  final List<double> levelOffsets;

  _SubtreeMetrics({
    required this.nodes,
    required this.boundsWidth,
    required this.boundsHeight,
    required this.rootRelX,
    required this.leftExtent,
    required this.rightExtent,
    required this.isTop,
    required this.levelOffsets,
  });
}
