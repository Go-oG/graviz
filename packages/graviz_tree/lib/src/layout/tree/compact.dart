import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

///紧凑树(不支持smooth)
class TreeCompactLayout<D> extends RectTreeLayout<D> {
  final TreeFitMode fitMode;
  final double padding;
  final Direction direction;
  final Align levelAlign;

  TreeCompactLayout({
    this.levelAlign = Align.start,
    this.direction = Direction.ttb,
    this.fitMode = TreeFitMode.contain,
    this.padding = 0,
    super.lineStyle,
    super.nodeGapFun,
    super.levelGapFun,
    super.levelGap,
    super.nodeGap,
    super.center,
    super.nodeSize,
    super.rootInCenter,
    super.sizeFun,
  });

  @override
  bool get supportChildLayout => false;

  @override
  bool get canDrillDown => false;

  @override
  void onLayout(view, dr, _) {
    final tree = dr.data;
    final root = tree.root;
    if (root == null) {
      return;
    }
    final l = _InnerLayout<D>(
      root,
      dr,
      sizeFun: sizeFun,
      defaultNodeSize: nodeSize ?? const Size.square(8),
      direction: direction,
      levelGapFun: levelGapFun,
      gapFun: nodeGapFun,
      levelAlign: levelAlign,
      padding: padding,
      fitMode: fitMode,
      defaultLevelGap: levelGap ?? 40,
      defaultNodeGap: nodeGap ?? 8,
    );

    l.doLayout(view.width, view.height);
    syncLineEdges(dr);
  }
}

final class _CompactNode<D> {
  final TreeNode<D> node;
  final Rect2LayoutAttr attr;
  final _CompactNode<D>? parent;
  final int number;
  final double nodeSize;
  final double nodeThickness;
  List<_CompactNode<D>> children = const [];

  double prelim = 0.0;
  double mod = 0.0;
  double change = 0.0;
  double shift = 0.0;
  double x = 0.0;
  double y = 0.0;

  _CompactNode<D>? thread;
  late _CompactNode<D> ancestor = this;

  _CompactNode({
    required this.node,
    required this.attr,
    required this.parent,
    required this.number,
    required this.nodeSize,
    required this.nodeThickness,
  });

  bool get isLeaf => children.isEmpty;
}

final class _InnerLayout<D> {
  final TreeNode<D> root;
  final TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> layout;
  final Fun2<TreeNode<D>, Size>? sizeFun;
  final Size defaultNodeSize;
  final Direction direction;
  final Align levelAlign;

  final double padding;
  final TreeFitMode fitMode;

  final double defaultLevelGap;
  final double defaultNodeGap;

  final Fun3<TreeNode<D>, TreeNode<D>, double>? gapFun;
  final Fun3<int, int, double>? levelGapFun;

  final bool _levelChangeOnYAxis;
  final int _levelChangeSign;
  final List<double> _sizeOfLevel = [];
  final List<_CompactNode<D>> _allNodes = [];
  double _boundsLeft = _max;
  double _boundsRight = _min;
  double _boundsTop = _max;
  double _boundsBottom = _min;

  _InnerLayout(
    this.root,
    this.layout, {
    required this.sizeFun,
    required this.defaultNodeSize,
    this.direction = Direction.ltr,
    this.levelAlign = Align.start,
    this.levelGapFun,
    this.gapFun,
    this.padding = 0,
    this.fitMode = TreeFitMode.contain,
    this.defaultLevelGap = 16,
    this.defaultNodeGap = 2,
  }) : _levelChangeOnYAxis = direction == Direction.ttb || direction == Direction.btt || direction == Direction.v,
       _levelChangeSign = (direction == Direction.btt || direction == Direction.rtl) ? -1 : 1;

  void doLayout(double width, double height) {
    final compactRoot = _buildShadowTree();
    _firstWalk(compactRoot, null);
    _secondWalk(compactRoot, -compactRoot.prelim, 0, 0.0);
    _applyToLayout(width, height);
  }

  _CompactNode<D> _buildShadowTree() {
    final customSizeFun = sizeFun;
    final fixedSize = defaultNodeSize;
    final yAxis = _levelChangeOnYAxis;

    _CompactNode<D> makeNode(TreeNode<D> node, _CompactNode<D>? parent, int number, int level) {
      final size = customSizeFun != null ? customSizeFun(node) : fixedSize;
      final attr = layout[node]
        ..width = size.width
        ..height = size.height;
      final nSize = yAxis ? size.width : size.height;
      final nThick = yAxis ? size.height : size.width;
      if (_sizeOfLevel.length <= level) {
        _sizeOfLevel.add(nThick);
      } else if (_sizeOfLevel[level] < nThick) {
        _sizeOfLevel[level] = nThick;
      }
      final compact = _CompactNode<D>(
        node: node,
        attr: attr,
        parent: parent,
        number: number,
        nodeSize: nSize,
        nodeThickness: nThick,
      );
      _allNodes.add(compact);
      return compact;
    }

    final compactRoot = makeNode(root, null, 1, 0);
    final nodeStack = <_CompactNode<D>>[compactRoot];
    final levelStack = <int>[0];
    while (nodeStack.isNotEmpty) {
      final current = nodeStack.removeLast();
      final level = levelStack.removeLast();
      final rawChildren = current.node.children;
      final childCount = rawChildren.length;
      if (childCount == 0) continue;
      final nextLevel = level + 1;
      final compactChildren = List<_CompactNode<D>>.generate(
        childCount,
        (i) => makeNode(rawChildren[i], current, i + 1, nextLevel),
        growable: false,
      );
      current.children = compactChildren;
      for (var i = childCount - 1; i >= 0; i--) {
        nodeStack.add(compactChildren[i]);
        levelStack.add(nextLevel);
      }
    }
    return compactRoot;
  }

  void _applyToLayout(double viewW, double viewH) {
    final spanW = _boundsRight - _boundsLeft;
    final spanH = _boundsBottom - _boundsTop;

    final safeSpanW = spanW <= 0 ? 1.0 : spanW;
    final safeSpanH = spanH <= 0 ? 1.0 : spanH;

    final pad = padding < 0 ? 0.0 : padding;

    if (fitMode == TreeFitMode.none) {
      final bLeft = _boundsLeft;
      final bTop = _boundsTop;
      for (var i = 0; i < _allNodes.length; i++) {
        final n = _allNodes[i];
        final lr = n.attr;
        lr.x = (n.x - bLeft) + pad;
        lr.y = (n.y - bTop) + pad;
      }
      return;
    }

    final availW = math.max(0.0, viewW - 2 * pad);
    final availH = math.max(0.0, viewH - 2 * pad);
    var sx = 1.0;
    var sy = 1.0;
    switch (fitMode) {
      case TreeFitMode.stretch:
        sx = availW / safeSpanW;
        sy = availH / safeSpanH;
        break;
      case TreeFitMode.contain:
        final s = math.min(availW / safeSpanW, availH / safeSpanH);
        sx = s;
        sy = s;
        break;
      case TreeFitMode.none:
        break;
    }

    final usedW = safeSpanW * sx;
    final usedH = safeSpanH * sy;

    final offX = pad + (availW - usedW) / 2.0;
    final offY = pad + (availH - usedH) / 2.0;
    final bLeft = _boundsLeft;
    final bTop = _boundsTop;

    for (var i = 0; i < _allNodes.length; i++) {
      final n = _allNodes[i];
      final lr = n.attr;
      lr.x = offX + (n.x - bLeft) * sx;
      lr.y = offY + (n.y - bTop) * sy;
      lr.width *= sx;
      lr.height *= sy;
    }
  }

  void _updateBounds(_CompactNode<D> n, double centerX, double centerY) {
    final lr = n.attr;
    final halfW = lr.width * 0.5;
    final halfH = lr.height * 0.5;
    final left = centerX - halfW;
    final right = centerX + halfW;
    final top = centerY - halfH;
    final bottom = centerY + halfH;
    if (_boundsLeft > left) _boundsLeft = left;
    if (_boundsRight < right) _boundsRight = right;
    if (_boundsTop > top) _boundsTop = top;
    if (_boundsBottom < bottom) _boundsBottom = bottom;
  }

  _CompactNode<D>? _nextLeft(_CompactNode<D> v) => v.isLeaf ? v.thread : v.children.first;

  _CompactNode<D>? _nextRight(_CompactNode<D> v) => v.isLeaf ? v.thread : v.children.last;

  _CompactNode<D> _ancestor(_CompactNode<D> vIMinus, _CompactNode<D> parentOfV, _CompactNode<D> defaultAncestor) {
    final ancestor = vIMinus.ancestor;
    return identical(ancestor.parent, parentOfV) ? ancestor : defaultAncestor;
  }

  void _moveSubtree(_CompactNode<D> wMinus, _CompactNode<D> wPlus, double shift) {
    final subtrees = wPlus.number - wMinus.number;
    final change = shift / subtrees;
    wPlus.change -= change;
    wPlus.shift += shift;
    wMinus.change += change;
    wPlus.prelim += shift;
    wPlus.mod += shift;
  }

  _CompactNode<D> _apportion(
    _CompactNode<D> v,
    _CompactNode<D> defaultAncestor,
    _CompactNode<D>? leftSibling,
    _CompactNode<D> parentOfV,
  ) {
    final w = leftSibling;
    if (w == null) {
      return defaultAncestor;
    }
    var vOPlus = v;
    var vIPlus = v;
    var vIMinus = w;
    var vOMinus = parentOfV.children.first;

    var sIPlus = vIPlus.mod;
    var sOPlus = vOPlus.mod;
    var sIMinus = vIMinus.mod;
    var sOMinus = vOMinus.mod;

    var nextRightVIMinus = _nextRight(vIMinus);
    var nextLeftVIPlus = _nextLeft(vIPlus);

    while (nextRightVIMinus != null && nextLeftVIPlus != null) {
      vIMinus = nextRightVIMinus;
      vIPlus = nextLeftVIPlus;
      vOMinus = _nextLeft(vOMinus)!;
      vOPlus = _nextRight(vOPlus)!;
      vOPlus.ancestor = v;
      final shift = (vIMinus.prelim + sIMinus) - (vIPlus.prelim + sIPlus) + _getDistance(vIMinus, vIPlus);

      if (shift > 0) {
        _moveSubtree(_ancestor(vIMinus, parentOfV, defaultAncestor), v, shift);
        sIPlus += shift;
        sOPlus += shift;
      }
      sIMinus += vIMinus.mod;
      sIPlus += vIPlus.mod;
      sOMinus += vOMinus.mod;
      sOPlus += vOPlus.mod;

      nextRightVIMinus = _nextRight(vIMinus);
      nextLeftVIPlus = _nextLeft(vIPlus);
    }

    if (nextRightVIMinus != null && _nextRight(vOPlus) == null) {
      vOPlus.thread = nextRightVIMinus;
      vOPlus.mod += sIMinus - sOPlus;
    }

    if (nextLeftVIPlus != null && _nextLeft(vOMinus) == null) {
      vOMinus.thread = nextLeftVIPlus;
      vOMinus.mod += sIPlus - sOMinus;
      defaultAncestor = v;
    }
    return defaultAncestor;
  }

  void _executeShifts(_CompactNode<D> v) {
    var shift = 0.0;
    var change = 0.0;
    final children = v.children;
    for (var i = children.length - 1; i >= 0; i--) {
      final w = children[i];
      change += w.change;
      w.prelim += shift;
      w.mod += shift;
      shift += w.shift + change;
    }
  }

  void _firstWalk(_CompactNode<D> v, _CompactNode<D>? leftSibling) {
    if (v.isLeaf) {
      if (leftSibling != null) {
        v.prelim = leftSibling.prelim + _getDistance(v, leftSibling);
      }
    } else {
      final children = v.children;
      var defaultAncestor = children.first;
      _CompactNode<D>? previousChild;
      for (var i = 0; i < children.length; i++) {
        final w = children[i];
        _firstWalk(w, previousChild);
        defaultAncestor = _apportion(w, defaultAncestor, previousChild, v);
        previousChild = w;
      }
      _executeShifts(v);
      final midpoint = (children.first.prelim + children.last.prelim) * 0.5;
      if (leftSibling != null) {
        v.prelim = leftSibling.prelim + _getDistance(v, leftSibling);
        v.mod = v.prelim - midpoint;
      } else {
        v.prelim = midpoint;
      }
    }
  }

  void _secondWalk(_CompactNode<D> v, double m, int level, double levelStart) {
    final levelSize = _sizeOfLevel[level];
    var x = v.prelim + m;
    final double y;
    if (levelAlign == Align.center) {
      y = levelStart + _levelChangeSign * (levelSize * 0.5);
    } else if (levelAlign == Align.start) {
      y = levelStart + _levelChangeSign * (v.nodeThickness * 0.5);
    } else {
      y = levelStart + _levelChangeSign * (levelSize - v.nodeThickness * 0.5);
    }
    final double px;
    final double py;
    if (_levelChangeOnYAxis) {
      px = x;
      py = y;
    } else {
      px = y;
      py = x;
    }
    v.x = px;
    v.y = py;
    _updateBounds(v, px, py);
    final children = v.children;
    if (children.isNotEmpty) {
      final nextLevelStart = levelStart + (levelSize + _levelGap(level, level + 1)) * _levelChangeSign;
      final nextM = m + v.mod;
      for (var i = 0; i < children.length; i++) {
        _secondWalk(children[i], nextM, level + 1, nextLevelStart);
      }
    }
  }

  double _getDistance(_CompactNode<D> v, _CompactNode<D> w) {
    final gap = gapFun != null ? gapFun!(v.node, w.node) : defaultNodeGap;
    return (v.nodeSize + w.nodeSize) * 0.5 + gap;
  }

  double _levelGap(int index1, int index2) {
    if (levelGapFun != null) return levelGapFun!(index1, index2);
    return defaultLevelGap;
  }
}

const double _max = 1.7e10;
const double _min = -1 * 1.7e10;
