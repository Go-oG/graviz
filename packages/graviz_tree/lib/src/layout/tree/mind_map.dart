import 'dart:collection';
import 'dart:math' as m;
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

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
    super.lineStyle,
    super.levelGap = 50,
    super.nodeGap = 10,
  });

  @override
  void onLayout(CoreMarkView view, TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> dr, _) {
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

    final (leftChildren, rightChildren) = _balanceChildren(root.children);
    if (leftChildren.isNotEmpty) {
      final leftProxy = _buildShadowTree(dr, root, rootLR, leftChildren, allAttrs, customSizeFun, fixedSize);
      _layoutTidy(leftProxy);
      _applyToRuntime(rootProxy: leftProxy, isLeft: true);
    }
    if (rightChildren.isNotEmpty) {
      final rightProxy = _buildShadowTree(dr, root, rootLR, rightChildren, allAttrs, customSizeFun, fixedSize);
      _layoutTidy(rightProxy);
      _applyToRuntime(rootProxy: rightProxy, isLeft: false);
    }
    fitRect2Attrs(attrs: allAttrs, viewSize: view.size, fitMode: fitMode, padding: padding);
    syncLineEdges(dr);
  }

  _MindNode<D> _buildShadowTree(
    TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> dr,
    TreeNode<D> realRoot,
    Rect2LayoutAttr rootAttr,
    List<TreeNode<D>> subsetChildren,
    List<Rect2LayoutAttr> allAttrs,
    Fun2<TreeNode<D>, Size>? customSizeFun,
    Size fixedSize,
  ) {
    _MindNode<D> makeNode(TreeNode<D> node, _MindNode<D> parent, int index) {
      final size = customSizeFun != null ? customSizeFun(node) : fixedSize;
      final attr = dr[node]
        ..width = size.width
        ..height = size.height;
      allAttrs.add(attr);
      return _MindNode<D>(parent: parent, node: node, attr: attr, index: index);
    }

    final rootInner = _MindNode<D>(parent: null, node: realRoot, attr: rootAttr, index: 0);
    final stack = <_MindNode<D>>[];
    final firstLevel = List<_MindNode<D>>.generate(subsetChildren.length, (i) {
      return makeNode(subsetChildren[i], rootInner, i);
    }, growable: false);
    rootInner.children = firstLevel;
    for (var i = firstLevel.length - 1; i >= 0; i--) {
      stack.add(firstLevel[i]);
    }

    while (stack.isNotEmpty) {
      final cur = stack.removeLast();
      final rawChildren = cur.node.children;
      final count = rawChildren.length;
      if (count == 0) continue;
      final kids = List<_MindNode<D>>.generate(count, (i) => makeNode(rawChildren[i], cur, i), growable: false);
      cur.children = kids;
      for (var i = count - 1; i >= 0; i--) {
        stack.add(kids[i]);
      }
    }
    return rootInner;
  }

  void _layoutTidy(_MindNode<D> root) {
    _firstWalk(root);
    _secondWalk(root, -root.prelim);
  }

  void _firstWalk(_MindNode<D> v) {
    final children = v.children;
    if (children.isEmpty) {
      final ls = v.leftSibling;
      v.prelim = ls == null ? 0.0 : ls.prelim + _separation(v, ls);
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
    if (ls != null) {
      v.prelim = ls.prelim + _separation(v, ls);
      v.modifier = v.prelim - midpoint;
    } else {
      v.prelim = midpoint;
    }
  }

  void _secondWalk(_MindNode<D> v, double modSum) {
    v.x = v.prelim + modSum;
    final children = v.children;
    if (children.isNotEmpty) {
      final nextMod = modSum + v.modifier;
      for (var i = 0; i < children.length; i++) {
        _secondWalk(children[i], nextMod);
      }
    }
  }

  _MindNode<D> _apportion(_MindNode<D> v, _MindNode<D> defaultAncestor) {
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

  void _moveSubtree(_MindNode<D> wm, _MindNode<D> wp, double shift) {
    final subtrees = wp.index - wm.index;
    if (subtrees <= 0) return;

    final change = shift / subtrees;
    wp.change -= change;
    wp.shift += shift;
    wm.change += change;
    wp.prelim += shift;
    wp.modifier += shift;
  }

  void _executeShifts(_MindNode<D> v) {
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

  _MindNode<D>? _nextLeft(_MindNode<D> v) => v.children.isNotEmpty ? v.children.first : v.thread;

  _MindNode<D>? _nextRight(_MindNode<D> v) => v.children.isNotEmpty ? v.children.last : v.thread;

  double _separation(_MindNode<D> a, _MindNode<D> b) {
    final rawGap = getNodeGap(a.node, b.node);
    final gap = rawGap > 0.0 ? rawGap : 0.0;
    final sizeGap = (a.attr.height + b.attr.height) * 0.5 + gap;
    return identical(a.node.parent, b.node.parent) ? sizeGap : sizeGap * 1.2;
  }

  void _applyToRuntime({
    required _MindNode<D> rootProxy,
    required bool isLeft,
  }) {
    final rootAttr = rootProxy.attr;
    final rootX = rootAttr.x;
    final rootW = rootAttr.width;
    final children = rootProxy.children;
    for (var i = 0; i < children.length; i++) {
      _applyRecursive(children[i], rootX, rootW, isLeft);
    }
  }

  void _applyRecursive(_MindNode<D> v, double parentX, double parentW, bool isLeft) {
    final node = v.node;
    final lr = v.attr;
    lr.y = v.x;
    final d = node.depth;
    final g = getLevelGap(d > 0 ? d - 1 : 0, d);
    final gap = g > 0.0 ? g : 0.0;
    final dx = (parentW + lr.width) * 0.5 + gap;
    final x = isLeft ? (parentX - dx) : (parentX + dx);
    lr.x = x;

    final children = v.children;
    if (children.isNotEmpty) {
      final w = lr.width;
      for (var i = 0; i < children.length; i++) {
        _applyRecursive(children[i], x, w, isLeft);
      }
    }
  }

  (List<TreeNode<D>>, List<TreeNode<D>>) _balanceChildren(List<TreeNode<D>> children) {
    final count = children.length;
    if (count == 0) return (<TreeNode<D>>[], <TreeNode<D>>[]);
    if (count == 1) return (<TreeNode<D>>[], <TreeNode<D>>[children.first]);

    final weights = List<int>.filled(count, 0);
    if (balanceMode == MindMapBalanceMode.childCount) {
      for (var i = 0; i < count; i++) {
        weights[i] = m.max(1, children[i].childCount);
      }
    } else {
      final stack = <TreeNode<D>>[];
      final leafOnly = balanceMode == MindMapBalanceMode.leafCount;
      for (var i = 0; i < count; i++) {
        var cnt = 0;
        stack.add(children[i]);
        while (stack.isNotEmpty) {
          final n = stack.removeLast();
          final kids = n.children;
          if (!leafOnly || kids.isEmpty) cnt++;
          if (kids.isNotEmpty) stack.addAll(kids);
        }
        weights[i] = cnt;
      }
    }

    final indices = List<int>.generate(count, (i) => i, growable: false)
      ..sort((a, b) => weights[b].compareTo(weights[a]));

    final left = <TreeNode<D>>[];
    final right = <TreeNode<D>>[];
    var sumL = 0;
    var sumR = 0;

    for (var i = 0; i < count; i++) {
      final idx = indices[i];
      final w = weights[idx];
      if (sumL <= sumR) {
        left.add(children[idx]);
        sumL += w;
      } else {
        right.add(children[idx]);
        sumR += w;
      }
    }

    if (!keepOrder) return (left, right);

    final leftSet = HashSet<TreeNode<D>>.identity()..addAll(left);
    final leftOrdered = <TreeNode<D>>[];
    final rightOrdered = <TreeNode<D>>[];
    for (var i = 0; i < count; i++) {
      final c = children[i];
      if (leftSet.contains(c)) {
        leftOrdered.add(c);
      } else {
        rightOrdered.add(c);
      }
    }
    return (leftOrdered, rightOrdered);
  }

  @override
  bool get canDrillDown => false;

  @override
  bool get supportChildLayout => false;
}

final class _MindNode<D> {
  final TreeNode<D> node;
  final Rect2LayoutAttr attr;
  final _MindNode<D>? parent;
  final int index;
  List<_MindNode<D>> children = const [];
  late _MindNode<D> ancestor = this;
  _MindNode<D>? thread;

  double prelim = 0.0;
  double modifier = 0.0;
  double change = 0.0;
  double shift = 0.0;
  double x = 0.0;

  _MindNode({required this.parent, required this.node, required this.attr, required this.index});

  _MindNode<D>? get leftSibling {
    final p = parent;
    if (p == null || index <= 0) return null;
    return p.children[index - 1];
  }
}
