import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

/// 生态树布局(D3版本)布局时不考虑节点大小，总视为 1
class TreeD3DendrogramLayout<D> extends RectTreeLayout<D> {
  final double padding;

  ///useCompactGap：false->叶子会铺满可用宽度 true：dx/dy 视为单位步长间距（更“紧凑”）
  final bool useCompactGap;
  final Direction direction;

  /// 分隔函数，用于分隔叶子之间的“单位距离”
  /// 默认：同父 1，不同父 2
  late final Fun3<TreeNode<D>, TreeNode<D>, double> splitFun;

  TreeD3DendrogramLayout({
    this.direction = Direction.ttb,
    this.useCompactGap = false,
    this.padding = 0,
    super.nodeGap,
    super.levelGap,
    super.nodeSize,
    super.sizeFun,
    Fun3<TreeNode<D>, TreeNode<D>, double>? splitFun,
    super.lineStyle,
    super.center,
    super.rootInCenter,
  }) : splitFun = splitFun ?? _defaultSplit;

  static double _defaultSplit<T>(TreeNode<T> a, TreeNode<T> b) => identical(a.parent, b.parent) ? 1.0 : 2.0;

  @override
  bool get supportChildLayout => false;

  @override
  bool get canDrillDown => false;

  @override
  void onLayout(CoreMarkView view, TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> dr, _) {
    final tree = dr.data;
    final root = tree.root;
    if (root == null) return;
    layoutNodes(view, dr, tree, padding);
    syncLineEdges(dr);
  }

  /// 仅计算节点位置（不含连线同步），供组合布局复用
  List<Rect2LayoutAttr> layoutNodes(
    CoreMarkView view,
    TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> layout,
    Tree<D> tree,
    double padding,
  ) {
    final root = tree.root!;
    final pad = padding < 0 ? 0.0 : padding;

    final vertical = direction == Direction.ttb || direction == Direction.btt || direction == Direction.v;

    final canvasDx = vertical ? view.width : view.height;
    final canvasDy = vertical ? view.height : view.width;

    final availDx = useCompactGap ? (nodeGap ?? 8) : (canvasDx - 2 * pad).clamp(0.0, double.infinity).toDouble();
    final availDy = useCompactGap ? (levelGap ?? 40) : (canvasDy - 2 * pad).clamp(0.0, double.infinity).toDouble();

    TreeNode<D>? prevLeaf;
    var xCursor = 0.0;
    final attrs = <Rect2LayoutAttr>[];

    root.visitAfter((node) {
      final lr = layout[node];
      attrs.add(lr);
      final children = node.children;
      final cnt = children.length;
      if (cnt > 0) {
        var sumX = 0.0;
        var maxChildY = double.negativeInfinity;
        for (var i = 0; i < cnt; i++) {
          final childAttr = layout[children[i]];
          sumX += childAttr.x;
          if (childAttr.y > maxChildY) maxChildY = childAttr.y;
        }
        lr.x = sumX / cnt;
        lr.y = maxChildY + 1.0;
      } else {
        if (prevLeaf != null) {
          final s = splitFun(node, prevLeaf!);
          final step = s.isFinite && s > 0 ? s : 1.0;
          xCursor += step;
          lr.x = xCursor;
        } else {
          lr.x = 0.0;
        }
        lr.y = 0.0;
        prevLeaf = node;
      }
      return VisitResult.continueVisit;
    });

    final rootLR = layout[root];
    final dir = direction;
    final maxDepth = useCompactGap ? 2 * pad + root.height * availDy : canvasDy;

    if (useCompactGap) {
      final rx = rootLR.x;
      final ry = rootLR.y;
      _applyNormalizedAndDirection(
        attrs,
        dir: dir,
        maxDepth: maxDepth,
        originX: rx,
        scaleX: availDx,
        padX: pad,
        originY: ry,
        scaleY: -availDy,
        padY: pad,
      );
    } else {
      final left = root.leafLeft();
      final right = root.leafRight();
      final s0 = splitFun(left, right);
      final s1 = splitFun(right, left);
      final half0 = (s0.isFinite ? s0 : 1.0) * 0.5;
      final half1 = (s1.isFinite ? s1 : 1.0) * 0.5;

      final x0 = layout[left].x - (half0 <= 0 ? 0.5 : half0);
      final x1 = layout[right].x + (half1 <= 0 ? 0.5 : half1);
      final dx = x1 - x0;
      final dy = rootLR.y;

      final double scaleX;
      final double padX;
      if (dx < 1e-9) {
        scaleX = 0.0;
        padX = pad + availDx * 0.5;
      } else {
        scaleX = availDx / dx;
        padX = pad;
      }

      final double scaleY;
      final double padY;
      if (dy < 1e-9) {
        // D3 cluster 在只有一个节点时把该节点放在起点
        scaleY = 0.0;
        padY = pad;
      } else {
        scaleY = -availDy / dy;
        padY = pad + availDy;
      }

      _applyNormalizedAndDirection(
        attrs,
        dir: dir,
        maxDepth: maxDepth,
        originX: x0,
        scaleX: scaleX,
        padX: padX,
        originY: 0.0,
        scaleY: scaleY,
        padY: padY,
      );
    }
    return attrs;
  }

  static void _applyNormalizedAndDirection(
    List<Rect2LayoutAttr> attrs, {
    required Direction dir,
    required double maxDepth,
    required double originX,
    required double scaleX,
    required double padX,
    required double originY,
    required double scaleY,
    required double padY,
  }) {
    switch (dir) {
      case Direction.ttb:
      case Direction.v:
        for (var i = 0; i < attrs.length; i++) {
          final lr = attrs[i];
          lr.x = (lr.x - originX) * scaleX + padX;
          lr.y = (lr.y - originY) * scaleY + padY;
        }
        return;
      case Direction.btt:
        for (var i = 0; i < attrs.length; i++) {
          final lr = attrs[i];
          lr.x = (lr.x - originX) * scaleX + padX;
          lr.y = maxDepth - ((lr.y - originY) * scaleY + padY);
        }
        return;
      case Direction.ltr:
      case Direction.h:
        for (var i = 0; i < attrs.length; i++) {
          final lr = attrs[i];
          final nx = (lr.x - originX) * scaleX + padX;
          final ny = (lr.y - originY) * scaleY + padY;
          lr.x = ny;
          lr.y = nx;
        }
        return;
      case Direction.rtl:
        for (var i = 0; i < attrs.length; i++) {
          final lr = attrs[i];
          final nx = (lr.x - originX) * scaleX + padX;
          final ny = (lr.y - originY) * scaleY + padY;
          lr.x = maxDepth - ny;
          lr.y = nx;
        }
        return;
    }
  }
}
