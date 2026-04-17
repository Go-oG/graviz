import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

/// 生态树布局（dendrogram transform）
class TreeDendrogramLayout<D> extends RectTreeLayout<D> {
  final Direction direction;
  final TreeFitMode fitMode;
  final double padding;

  TreeDendrogramLayout({
    this.direction = Direction.ttb,
    this.fitMode = TreeFitMode.contain,
    this.padding = 0,
    super.nodeGapFun,
    super.levelGapFun,
    super.levelGap,
    super.lineStyle,
    super.nodeGap,
    super.nodeSize,
    super.sizeFun,
  });

  @override
  bool get supportChildLayout => false;

  @override
  bool get canDrillDown => false;

  @override
  void onLayout(CoreMarkView view, TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> layout, _) {
    final tree = layout.data;
    final root = tree.root;
    if (root == null) return;

    final maxHeight = root.height;
    final yList = List<double>.filled(maxHeight + 1, 0.0);
    for (var i = 1; i <= maxHeight; i++) {
      yList[i] = yList[i - 1] + getLevelGap(i - 1, i);
    }

    final baseDir = _baseDirection(direction);
    final attrs = _layoutWholeTree(layout, root, baseDir, yList);

    if (direction == Direction.v || direction == Direction.h) {
      _applyVHMirror(layout, direction, root);
    } else if (direction == Direction.btt || direction == Direction.rtl) {
      _applyDirection(attrs, direction);
    }
    fitRect2Attrs(
      attrs: attrs,
      viewSize: view.size,
      fitMode: fitMode,
      padding: padding,
    );
    syncLineEdges(layout);
  }

  List<Rect2LayoutAttr> _layoutWholeTree(
    TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> layout,
    TreeNode<D> root,
    Direction dir,
    List<double> yList,
  ) {
    final vertical = (dir == Direction.ttb || dir == Direction.btt);
    final customSizeFun = sizeFun;
    final fixedSize = nodeSize ?? const Size.square(8);
    final attrs = <Rect2LayoutAttr>[];

    // 迭代后序遍历（O(N) 一次完成尺寸重置、主轴定位、叶节点排布与内部节点居中，消除原队列的 O(K^2) 扫描）
    final nodeStack = <TreeNode<D>>[root];
    final stateStack = <int>[0]; // 0 = 首次展开子节点, 1 = 后序汇总
    final leftStack = <double>[];
    final rightStack = <double>[];

    var offset = 0.0;
    TreeNode<D>? prevLeaf;

    while (nodeStack.isNotEmpty) {
      final node = nodeStack.removeLast();
      final state = stateStack.removeLast();
      final children = node.children;

      if (state == 0) {
        final lr = layout[node];
        final size = customSizeFun != null ? customSizeFun(node) : fixedSize;
        lr.width = size.width;
        lr.height = size.height;
        final main = yList[node.depth];
        if (vertical) {
          lr.y = main;
        } else {
          lr.x = main;
        }
        attrs.add(lr);

        if (children.isEmpty) {
          final double coord;
          if (vertical) {
            coord = offset + lr.width * 0.5;
            lr.x = coord;
            offset += lr.width + getNodeGap(prevLeaf ?? node, node);
          } else {
            coord = offset + lr.height * 0.5;
            lr.y = coord;
            offset += lr.height + getNodeGap(prevLeaf ?? node, node);
          }
          prevLeaf = node;
          leftStack.add(coord);
          rightStack.add(coord);
        } else {
          nodeStack.add(node);
          stateStack.add(1);
          for (var i = children.length - 1; i >= 0; i--) {
            nodeStack.add(children[i]);
            stateStack.add(0);
          }
        }
      } else {
        final childCount = children.length;
        final base = leftStack.length - childCount;
        final leftCoord = leftStack[base];
        final rightCoord = rightStack[base + childCount - 1];
        leftStack.length = base;
        rightStack.length = base;

        final lr = layout[node];
        final mid = (leftCoord + rightCoord) * 0.5;
        if (vertical) {
          lr.x = mid;
        } else {
          lr.y = mid;
        }
        leftStack.add(leftCoord);
        rightStack.add(rightCoord);
      }
    }

    final rootLR = layout[root];
    if (vertical) {
      if (!rootLR.x.isFinite) rootLR.x = 0.0;
    } else {
      if (!rootLR.y.isFinite) rootLR.y = 0.0;
    }
    return attrs;
  }

  void _applyVHMirror(
    TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> layout,
    Direction dir,
    TreeNode<D> root,
  ) {
    final kids = root.children;
    if (kids.length <= 1) return;

    final mid = kids.length ~/ 2;
    final mirrorY = (dir == Direction.v);
    final stack = <TreeNode<D>>[];
    for (var i = 0; i < mid; i++) {
      stack.add(kids[i]);
    }
    while (stack.isNotEmpty) {
      final n = stack.removeLast();
      final lr = layout[n];
      if (mirrorY) {
        lr.y = -lr.y;
      } else {
        lr.x = -lr.x;
      }
      final children = n.children;
      if (children.isNotEmpty) {
        stack.addAll(children);
      }
    }

    final rootLR = layout[root];
    if (mirrorY) {
      rootLR.y = 0.0;
    } else {
      rootLR.x = 0.0;
    }
  }

  void _applyDirection(List<Rect2LayoutAttr> attrs, Direction dir) {
    if (dir == Direction.btt) {
      var minY = double.infinity;
      var maxY = double.negativeInfinity;
      for (var i = 0; i < attrs.length; i++) {
        final y = attrs[i].y;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
      final sumY = minY + maxY;
      for (var i = 0; i < attrs.length; i++) {
        attrs[i].y = sumY - attrs[i].y;
      }
    } else if (dir == Direction.rtl) {
      var minX = double.infinity;
      var maxX = double.negativeInfinity;
      for (var i = 0; i < attrs.length; i++) {
        final x = attrs[i].x;
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
      }
      final sumX = minX + maxX;
      for (var i = 0; i < attrs.length; i++) {
        attrs[i].x = sumX - attrs[i].x;
      }
    }
  }

  Direction _baseDirection(Direction dir) {
    if (dir == Direction.v) return Direction.ttb;
    if (dir == Direction.h) return Direction.ltr;
    if (dir == Direction.btt) return Direction.ttb;
    if (dir == Direction.rtl) return Direction.ltr;
    return dir;
  }
}
