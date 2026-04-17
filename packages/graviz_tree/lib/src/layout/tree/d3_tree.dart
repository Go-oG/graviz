import 'dart:math' as math;

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

/// Buchheim-Tarjan-Viswanathan tidy tree（D3 tree 类似）
/// - diff=false：使用 Buchheim 线性算法求 tidy x，相对坐标后 fit-to-rect
/// - diff=true：跳过 tidy，直接按网格（gap）放置（更快，更可控）
///本布局不考虑节点宽高（按点布局）
///如需考虑节点大小建议使用Compact布局
class TreeD3Layout<D> extends RectTreeLayout<D> {
  final TreeFitMode fitMode;

  /// 分离函数：相邻节点间距（单位距离）默认：同父 1，不同父 2
  final Fun3<TreeNode<D>, TreeNode<D>, double> splitFun;

  /// true：跳过 tidy仅用网格缩放（gap）布局
  final bool skipTidy;

  /// 是否使用 nodeSize（D3 的 nodeSize 模式）
  /// - true：tidy 算法得到的相对 x/y，以 gap 像素为单位映射（不再按视图拉伸）
  /// - false：走 fitMode（stretch/contain）
  final bool useNodeSize;
  final bool diffScaleToFit;
  final Direction direction;
  final double padding;

  TreeD3Layout({
    this.fitMode = TreeFitMode.stretch,
    this.useNodeSize = true,
    this.skipTidy = false,
    this.direction = Direction.ttb,
    this.padding = 0,
    this.diffScaleToFit = true,
    Fun3<TreeNode<D>, TreeNode<D>, double>? splitFun,
    super.lineStyle,
    super.nodeGap,
    super.levelGap,
    super.center,
    super.nodeSize,
    super.rootInCenter,
  }) : splitFun = splitFun ?? _defaultSplit;

  static double _defaultSplit<T>(TreeNode<T> a, TreeNode<T> b) => identical(a.parent, b.parent) ? 1.0 : 2.0;

  @override
  bool get supportChildLayout => false;

  @override
  bool get canDrillDown => false;

  @override
  bool get supportExpandCollapse => true;

  @override
  void onLayout(CoreMarkView view, TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> layout, _) {
    final root = layout.data.root;
    if (root == null) return;
    layoutNodes(view, layout);
    syncLineEdges(layout);
  }

  /// 仅计算节点位置（不含连线同步），供组合布局复用
  List<Rect2LayoutAttr> layoutNodes(CoreMarkView view, TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> layout) {
    final root = layout.data.root;
    if (root == null) return const [];
    if (skipTidy) {
      return _applyDiffLayout(root, layout, view);
    }

    final allNodes = <_D3Node<D>>[];
    final innerRoot = _buildShadowTree(root, layout, allNodes);
    _firstWalk(innerRoot);

    var minX = double.infinity;
    var maxX = double.negativeInfinity;
    var minY = double.infinity;
    var maxY = double.negativeInfinity;

    void secondWalk(_D3Node<D> v, double modSum, int depth) {
      final x = v.prelim + modSum;
      final y = depth.toDouble();
      final lr = v.attr;
      lr.x = x;
      lr.y = y;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;

      final children = v.children;
      if (children.isNotEmpty) {
        final nextModSum = modSum + v.modifier;
        final nextDepth = depth + 1;
        for (var i = 0; i < children.length; i++) {
          secondWalk(children[i], nextModSum, nextDepth);
        }
      }
    }

    secondWalk(innerRoot, 0.0, 0);
    final attrs = List<Rect2LayoutAttr>.generate(allNodes.length, (i) => allNodes[i].attr, growable: false);
    _fitAttrsToView(attrs, minX, maxX, minY, maxY, view);
    return attrs;
  }

  void _firstWalk(_D3Node<D> v) {
    final children = v.children;
    if (children.isEmpty) {
      final ls = v.leftSibling;
      if (ls == null) {
        v.prelim = 0.0;
      } else {
        v.prelim = ls.prelim + _safeSplit(v.node, ls.node);
      }
      return;
    }

    var defaultAncestor = children.first;
    for (var i = 0; i < children.length; i++) {
      final w = children[i];
      _firstWalk(w);
      defaultAncestor = _apportion(w, defaultAncestor);
    }
    _executeShifts(v);

    final midpoint = (children.first.prelim + children.last.prelim) * 0.5;
    final ls = v.leftSibling;
    if (ls == null) {
      v.prelim = midpoint;
    } else {
      v.prelim = ls.prelim + _safeSplit(v.node, ls.node);
      v.modifier = v.prelim - midpoint;
    }
  }

  _D3Node<D> _apportion(_D3Node<D> v, _D3Node<D> defaultAncestor) {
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

      final shift = (vim.prelim + sim) - (vip.prelim + sip) + _safeSplit(vim.node, vip.node);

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

  void _moveSubtree(_D3Node<D> wm, _D3Node<D> wp, double shift) {
    final subtrees = wp.index - wm.index;
    if (subtrees <= 0) return;

    final change = shift / subtrees;
    wp.change -= change;
    wp.shift += shift;
    wm.change += change;
    wp.prelim += shift;
    wp.modifier += shift;
  }

  void _executeShifts(_D3Node<D> v) {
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

  void _fitAttrsToView(
    List<Rect2LayoutAttr> attrs,
    double minX,
    double maxX,
    double minY,
    double maxY,
    CoreMarkView view,
  ) {
    final pad = padding < 0 ? 0.0 : padding;
    final vertical = direction == Direction.ttb || direction == Direction.btt || direction == Direction.v;

    final rawW = vertical ? view.width : view.height;
    final rawH = vertical ? view.height : view.width;

    final availW = math.max(0.0, rawW - 2 * pad);
    final availH = math.max(0.0, rawH - 2 * pad);

    final spanX = math.max(1e-9, maxX - minX);
    final spanY = math.max(1e-9, maxY - minY);

    var sx = 1.0;
    var sy = 1.0;
    var offsetX = 0.0;
    var offsetY = 0.0;

    if (useNodeSize) {
      sx = nodeGap ?? 8;
      sy = levelGap ?? 40;
      final contentW = spanX * sx;
      final contentH = spanY * sy;
      if (fitMode != TreeFitMode.none) {
        offsetX = math.max(0.0, (availW - contentW) * 0.5);
        offsetY = math.max(0.0, (availH - contentH) * 0.5);
      }
    } else {
      if (fitMode == TreeFitMode.stretch) {
        sx = availW / spanX;
        sy = availH / spanY;
      } else if (fitMode == TreeFitMode.contain) {
        final s = math.min(availW / spanX, availH / spanY);
        sx = s;
        sy = s;
      }

      final usedW = (maxX - minX) * sx;
      final usedH = (maxY - minY) * sy;
      offsetX = (availW - usedW) * 0.5;
      offsetY = (availH - usedH) * 0.5;
    }

    final baseX = pad + offsetX - minX * sx;
    final baseY = pad + offsetY - minY * sy;
    _transformCoords(attrs, sx, sy, baseX, baseY, rawH);
  }

  void _transformCoords(
    List<Rect2LayoutAttr> attrs,
    double sx,
    double sy,
    double baseX,
    double baseY,
    double rawH,
  ) {
    switch (direction) {
      case Direction.ttb:
      case Direction.v:
        for (var i = 0; i < attrs.length; i++) {
          final lr = attrs[i];
          lr.x = baseX + lr.x * sx;
          lr.y = baseY + lr.y * sy;
        }
        return;
      case Direction.btt:
        for (var i = 0; i < attrs.length; i++) {
          final lr = attrs[i];
          lr.x = baseX + lr.x * sx;
          lr.y = rawH - (baseY + lr.y * sy);
        }
        return;
      case Direction.ltr:
      case Direction.h:
        for (var i = 0; i < attrs.length; i++) {
          final lr = attrs[i];
          final x = baseX + lr.x * sx;
          final y = baseY + lr.y * sy;
          lr.x = y;
          lr.y = x;
        }
        return;
      case Direction.rtl:
        for (var i = 0; i < attrs.length; i++) {
          final lr = attrs[i];
          final x = baseX + lr.x * sx;
          final y = baseY + lr.y * sy;
          lr.x = rawH - y;
          lr.y = x;
        }
        return;
    }
  }

  List<Rect2LayoutAttr> _applyDiffLayout(
    TreeNode<D> root,
    TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> layout,
    CoreMarkView view,
  ) {
    final pad = padding < 0 ? 0.0 : padding;
    final vertical = direction == Direction.ttb || direction == Direction.btt || direction == Direction.v;
    final rawW = vertical ? view.width : view.height;
    final rawH = vertical ? view.height : view.width;
    final availW = math.max(0.0, rawW - 2 * pad);
    final availH = math.max(0.0, rawH - 2 * pad);

    final gapX = nodeGap ?? 8;
    final gapY = levelGap ?? 40;

    final nodes = <TreeNode<D>>[];
    final attrs = <Rect2LayoutAttr>[];
    final exp = layout.expansionController;
    final checkExpand = exp != null && !exp.isAllExpanded;
    final stack = <TreeNode<D>>[root];
    var leafCounter = 0;

    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      final lr = layout[node];
      nodes.add(node);
      attrs.add(lr);
      final rawChildren = node.children;
      if (rawChildren.isEmpty || (checkExpand && !exp.isExpanded(node))) {
        lr.x = leafCounter * gapX;
        leafCounter++;
      } else {
        for (var i = rawChildren.length - 1; i >= 0; i--) {
          stack.add(rawChildren[i]);
        }
      }
      lr.y = node.depth * gapY;
    }

    var minX = double.infinity;
    var maxX = double.negativeInfinity;
    var minY = double.infinity;
    var maxY = double.negativeInfinity;

    for (var i = nodes.length - 1; i >= 0; i--) {
      final n = nodes[i];
      final lr = attrs[i];
      final rawChildren = n.children;
      if (rawChildren.isNotEmpty && (!checkExpand || exp.isExpanded(n))) {
        var cMinX = double.infinity;
        var cMaxX = double.negativeInfinity;
        for (var j = 0; j < rawChildren.length; j++) {
          final cx = layout[rawChildren[j]].x;
          if (cx < cMinX) cMinX = cx;
          if (cx > cMaxX) cMaxX = cx;
        }
        lr.x = (cMinX + cMaxX) * 0.5;
      }
      final x = lr.x;
      final y = lr.y;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }

    final rawSpanX = maxX - minX;
    final rawSpanY = maxY - minY;
    final spanX = math.max(1e-9, rawSpanX);
    final spanY = math.max(1e-9, rawSpanY);
    var s = 1.0;
    var offsetX = rawSpanX.abs() < 1e-9 ? availW * 0.5 : 0.0;
    var offsetY = rawSpanY.abs() < 1e-9 ? availH * 0.5 : 0.0;

    if (diffScaleToFit) {
      if (rawSpanX.abs() >= 1e-9 || rawSpanY.abs() >= 1e-9) {
        s = math.min(availW / spanX, availH / spanY);
        offsetX = rawSpanX.abs() < 1e-9 ? availW * 0.5 : (availW - spanX * s) * 0.5;
        offsetY = rawSpanY.abs() < 1e-9 ? availH * 0.5 : (availH - spanY * s) * 0.5;
      }
    } else {
      if (rawSpanX.abs() >= 1e-9 && spanX < availW) offsetX = (availW - spanX) * 0.5;
      if (rawSpanY.abs() >= 1e-9 && spanY < availH) offsetY = (availH - spanY) * 0.5;
    }

    final baseX = pad + offsetX - minX * s;
    final baseY = pad + offsetY - minY * s;
    _transformCoords(attrs, s, s, baseX, baseY, rawH);
    return attrs;
  }

  double _safeSplit(TreeNode<D> a, TreeNode<D> b) {
    final v = splitFun(a, b);
    if (!v.isFinite || v <= 0) return 1.0;
    return v;
  }

  _D3Node<D>? _nextLeft(_D3Node<D> v) => v.children.isNotEmpty ? v.children.first : v.thread;

  _D3Node<D>? _nextRight(_D3Node<D> v) => v.children.isNotEmpty ? v.children.last : v.thread;

  _D3Node<D> _buildShadowTree(
    TreeNode<D> root,
    TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> layout,
    List<_D3Node<D>> allNodes,
  ) {
    final exp = layout.expansionController;
    final checkExpand = exp != null && !exp.isAllExpanded;
    final innerRoot = _D3Node<D>(parent: null, node: root, attr: layout[root], index: 0);
    allNodes.add(innerRoot);
    final stack = <_D3Node<D>>[innerRoot];
    while (stack.isNotEmpty) {
      final p = stack.removeLast();
      final rawKids = p.node.children;
      if (rawKids.isEmpty || (checkExpand && !exp.isExpanded(p.node))) continue;
      final kids = List<_D3Node<D>>.generate(rawKids.length, (i) {
        final childNode = rawKids[i];
        final inner = _D3Node<D>(parent: p, node: childNode, attr: layout[childNode], index: i);
        allNodes.add(inner);
        return inner;
      }, growable: false);
      p.children = kids;
      for (var i = kids.length - 1; i >= 0; i--) {
        stack.add(kids[i]);
      }
    }
    return innerRoot;
  }
}

final class _D3Node<D> {
  final TreeNode<D> node;
  final Rect2LayoutAttr attr;
  final _D3Node<D>? parent;
  final int index;
  List<_D3Node<D>> children = const [];
  late _D3Node<D> ancestor = this;
  _D3Node<D>? thread;

  double prelim = 0.0;
  double modifier = 0.0;
  double change = 0.0;
  double shift = 0.0;

  _D3Node({required this.parent, required this.node, required this.attr, required this.index});

  _D3Node<D>? get leftSibling {
    final p = parent;
    if (p == null || index <= 0) return null;
    return p.children[index - 1];
  }
}
