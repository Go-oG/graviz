import 'dart:collection';
import 'dart:math' as m;
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

enum IndentedSplitMode { nodeCount, leafCount }

enum IndentType {
  ///子节点紧挨着父节点边缘（考虑父子宽度）
  abut,

  ///基于层级的固定缩进（不随父节点宽度变化）
  align,
}

/// 缩进树布局
class TreeIndentedLayout<D> extends RectTreeLayout<D> {
  final Direction direction;
  final TreeFitMode fitMode;
  final double padding;
  final IndentedSplitMode splitMode;
  final IndentType indentType;

  /// align 模式下“每层缩进步长”（像素）
  /// 若为 null：默认用 nodeGap（或 getNodeGap(root, child)）
  final double? alignIndentStep;

  /// h 模式分组时是否保持原 children 顺序
  /// true：先均衡分组，组内保持原顺序
  /// false：按权重排序后贪心分组（更均衡但顺序会变化）
  final bool keepChildOrderInSplit;

  TreeIndentedLayout({
    this.direction = Direction.ttb,
    this.fitMode = TreeFitMode.none,
    this.padding = 0,
    this.splitMode = IndentedSplitMode.nodeCount,
    this.indentType = IndentType.abut,
    this.alignIndentStep,
    this.keepChildOrderInSplit = true,
    super.lineStyle = const StepLineStyle.before(),
    super.nodeGapFun,
    super.levelGapFun,
    super.levelGap = 20,
    super.nodeGap = 10,
  });

  @override
  bool get optShowNode => true;

  @override
  bool get supportChildLayout => false;

  @override
  bool get canDrillDown => false;

  @override
  void onLayout(CoreMarkView view, TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> dr, _) {
    final tree = dr.data;
    final root = tree.root;
    if (root == null) return;

    final allAttrs = <Rect2LayoutAttr>[];
    final dir = _normalizeDirection(direction);
    if (dir == Direction.h) {
      _layoutHorizontalSplit(dr, root, allAttrs);
    } else {
      _layoutColumn(dr, root, dir, startY: 0.0, allAttrs: allAttrs);
    }

    fitRect2Attrs(attrs: allAttrs, viewSize: view.size, fitMode: fitMode, padding: padding);
    syncLineEdges(dr);
  }

  Direction _normalizeDirection(Direction d) {
    if (d == Direction.h) return Direction.h;
    if (d == Direction.rtl) return Direction.rtl;
    return Direction.ltr;
  }

  void _layoutColumn(
    TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> layout,
    TreeNode<D> root,
    Direction dir, {
    required double startY,
    required List<Rect2LayoutAttr> allAttrs,
  }) {
    final customSizeFun = sizeFun;
    final fixedSize = nodeSize ?? const Size.square(8);
    final isLtr = dir == Direction.ltr;
    final isAbut = indentType == IndentType.abut;

    final rootSize = customSizeFun != null ? customSizeFun(root) : fixedSize;
    final rootLR = layout[root]
      ..width = rootSize.width
      ..height = rootSize.height
      ..x = 0.0
      ..y = startY + rootSize.height * 0.5;
    allAttrs.add(rootLR);

    var cursorY = startY + rootSize.height + _rowGap(root);
    final rootChildren = root.children;
    if (rootChildren.isEmpty) return;

    final nodeStack = <TreeNode<D>>[];
    final pxStack = <double>[];
    final pwStack = <double>[];
    for (var i = rootChildren.length - 1; i >= 0; i--) {
      nodeStack.add(rootChildren[i]);
      pxStack.add(0.0);
      pwStack.add(rootLR.width);
    }

    while (nodeStack.isNotEmpty) {
      final node = nodeStack.removeLast();
      final parentX = pxStack.removeLast();
      final parentW = pwStack.removeLast();

      final size = customSizeFun != null ? customSizeFun(node) : fixedSize;
      final lr = layout[node]
        ..width = size.width
        ..height = size.height;
      allAttrs.add(lr);

      final x = _computeChildX(node.parent!, node, parentX, parentW, lr.width, isLtr, isAbut);
      lr.x = x;
      lr.y = cursorY + lr.height * 0.5;
      cursorY += lr.height + _rowGap(node);

      final children = node.children;
      for (var i = children.length - 1; i >= 0; i--) {
        nodeStack.add(children[i]);
        pxStack.add(x);
        pwStack.add(lr.width);
      }
    }
  }

  void _layoutHorizontalSplit(
    TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> layout,
    TreeNode<D> root,
    List<Rect2LayoutAttr> allAttrs,
  ) {
    final customSizeFun = sizeFun;
    final fixedSize = nodeSize ?? const Size.square(8);
    final rootSize = customSizeFun != null ? customSizeFun(root) : fixedSize;
    final rootLR = layout[root]
      ..width = rootSize.width
      ..height = rootSize.height
      ..x = 0.0
      ..y = rootSize.height * 0.5;
    allAttrs.add(rootLR);

    if (root.childCount == 0) return;
    final (leftRoots, rightRoots) = _splitChildrenBalanced(root.children);
    final startY = rootLR.y + rootLR.height * 0.5 + _rowGapForRootToFirstRow();

    _layoutSubtreeListAsColumn(
      layout: layout,
      subRoots: leftRoots,
      isLtr: false,
      startY: startY,
      rootX: rootLR.x,
      rootWidth: rootLR.width,
      allAttrs: allAttrs,
      customSizeFun: customSizeFun,
      fixedSize: fixedSize,
    );

    _layoutSubtreeListAsColumn(
      layout: layout,
      subRoots: rightRoots,
      isLtr: true,
      startY: startY,
      rootX: rootLR.x,
      rootWidth: rootLR.width,
      allAttrs: allAttrs,
      customSizeFun: customSizeFun,
      fixedSize: fixedSize,
    );
  }

  void _layoutSubtreeListAsColumn({
    required TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> layout,
    required List<TreeNode<D>> subRoots,
    required bool isLtr,
    required double startY,
    required double rootX,
    required double rootWidth,
    required List<Rect2LayoutAttr> allAttrs,
    required Fun2<TreeNode<D>, Size>? customSizeFun,
    required Size fixedSize,
  }) {
    if (subRoots.isEmpty) return;
    final isAbut = indentType == IndentType.abut;
    var cursorY = startY;
    final nodeStack = <TreeNode<D>>[];
    final pxStack = <double>[];
    final pwStack = <double>[];

    for (var r = 0; r < subRoots.length; r++) {
      nodeStack.add(subRoots[r]);
      pxStack.add(rootX);
      pwStack.add(rootWidth);

      while (nodeStack.isNotEmpty) {
        final node = nodeStack.removeLast();
        final parentX = pxStack.removeLast();
        final parentW = pwStack.removeLast();

        final size = customSizeFun != null ? customSizeFun(node) : fixedSize;
        final lr = layout[node]
          ..width = size.width
          ..height = size.height;
        allAttrs.add(lr);

        final x = _computeChildX(node.parent!, node, parentX, parentW, lr.width, isLtr, isAbut);
        lr.x = x;
        lr.y = cursorY + lr.height * 0.5;
        cursorY += lr.height + _rowGap(node);

        final children = node.children;
        for (var i = children.length - 1; i >= 0; i--) {
          nodeStack.add(children[i]);
          pxStack.add(x);
          pwStack.add(lr.width);
        }
      }
    }
  }

  double _computeChildX(
    TreeNode<D> parent,
    TreeNode<D> node,
    double parentX,
    double parentW,
    double nodeW,
    bool isLtr,
    bool isAbut,
  ) {
    final double indent;
    if (isAbut) {
      final rawGap = getNodeGap(parent, node);
      final gap = rawGap > 0.0 ? rawGap : 0.0;
      indent = (parentW + nodeW) * 0.5 + gap;
    } else {
      final step = alignIndentStep ?? nodeGap ?? m.max(0.0, getNodeGap(parent, node));
      indent = step > 0.0 ? step : 0.0;
    }
    return isLtr ? (parentX + indent) : (parentX - indent);
  }

  double _rowGap(TreeNode<D> node) {
    final d = node.depth;
    return getLevelGap(d > 0 ? d - 1 : 0, d);
  }

  double _rowGapForRootToFirstRow() => getLevelGap(0, 1);

  (List<TreeNode<D>> left, List<TreeNode<D>> right) _splitChildrenBalanced(List<TreeNode<D>> children) {
    final count = children.length;
    if (count == 0) return (<TreeNode<D>>[], <TreeNode<D>>[]);
    if (count == 1) return (<TreeNode<D>>[], <TreeNode<D>>[children.first]);

    final weights = List<int>.filled(count, 0);
    final stack = <TreeNode<D>>[];
    final countNodes = splitMode == IndentedSplitMode.nodeCount;
    for (var i = 0; i < count; i++) {
      var w = 0;
      stack.add(children[i]);
      while (stack.isNotEmpty) {
        final n = stack.removeLast();
        final kids = n.children;
        if (countNodes) {
          w++;
        } else if (kids.isEmpty) {
          w++;
        }
        if (kids.isNotEmpty) {
          stack.addAll(kids);
        }
      }
      weights[i] = w;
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

    if (keepChildOrderInSplit) {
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

    return (left, right);
  }
}
