import 'dart:math';

import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

/// 随机布局
class GRandomLayout<V, E> extends RectStaticGraphLayout<V, E> {
  final int maxIterations;
  final bool useFullCanvas;

  // 碰撞检测遍历复用字段，消除最多 100*N 次闭包分配与叶子 HashMap 查找
  double _colX = 0;
  double _colY = 0;
  double _colR = 0;
  double _colSpace = 0;
  double _colPadding = 0;
  bool _collisionFound = false;

  GRandomLayout({
    this.maxIterations = 100,
    this.useFullCanvas = true,
    super.nodeSpaceFun,
    super.sort,
  });

  static double _getX(Rect2LayoutAttr attr) => attr.x;

  static double _getY(Rect2LayoutAttr attr) => attr.y;

  @override
  void onLayout(CoreMarkView view, GRectRuntime<V, E> layout, _) {
    final double width = view.width;
    final double height = view.height;
    final fullWidth = useFullCanvas ? width : width / 2;
    final fullHeight = useFullCanvas ? height : height / 2;
    final offsetX = useFullCanvas ? 0.0 : width / 4;
    final offsetY = useFullCanvas ? 0.0 : height / 4;

    final layoutNodes = layout.vertexNodeMap.keys.toList();
    if (layoutNodes.isEmpty) return;
    if (sort != null) {
      sortIfNeed(layoutNodes);
    }

    final tree = QuadTree<Rect2LayoutAttr>(
      _getX,
      _getY,
      offsetX,
      offsetY,
      offsetX + fullWidth,
      offsetY + fullHeight,
    );
    final random = Random();
    // 已放置节点的最大半径，随插入增量维护，避免每次碰撞检测重扫整棵树
    var maxPlacedRadius = 0.0;

    for (var i = 0; i < layoutNodes.length; i++) {
      final node = layoutNodes[i];
      final attr = layout[node];
      final nodeR = attr.maxSide * 0.5;
      final space = getNodeSpace(node);

      final minX = offsetX + nodeR;
      final maxX = offsetX + fullWidth - nodeR;
      final minY = offsetY + nodeR;
      final maxY = offsetY + fullHeight - nodeR;

      if (maxX < minX || maxY < minY) {
        attr.x = offsetX + fullWidth * 0.5;
        attr.y = offsetY + fullHeight * 0.5;
        tree.add(attr);
        if (nodeR > maxPlacedRadius) maxPlacedRadius = nodeR;
        continue;
      }

      final spanX = maxX - minX;
      final spanY = maxY - minY;
      _colR = nodeR;
      _colSpace = space;
      _colPadding = nodeR + space + maxPlacedRadius;

      bool placed = false;
      int c = maxIterations;

      while (c > 0) {
        final x = minX + random.nextDouble() * spanX;
        final y = minY + random.nextDouble() * spanY;
        _colX = x;
        _colY = y;
        _collisionFound = false;
        tree.visit(_visitCollision);
        if (!_collisionFound) {
          attr.x = x;
          attr.y = y;
          tree.add(attr);
          placed = true;
          break;
        }
        c--;
      }
      if (!placed) {
        attr.x = minX + random.nextDouble() * spanX;
        attr.y = minY + random.nextDouble() * spanY;
        tree.add(attr);
      }
      if (nodeR > maxPlacedRadius) maxPlacedRadius = nodeR;
    }
  }

  VisitResult _visitCollision(
    QuadNode<Rect2LayoutAttr> quadNode,
    double x1,
    double y1,
    double x2,
    double y2,
  ) {
    if (_collisionFound) {
      return VisitResult.stop;
    }

    final pad = _colPadding;
    if (_colX + pad < x1 ||
        _colX - pad > x2 ||
        _colY + pad < y1 ||
        _colY - pad > y2) {
      return VisitResult.skipChildren;
    }

    if (quadNode.data != null) {
      QuadNode<Rect2LayoutAttr>? leaf = quadNode;
      final x = _colX;
      final y = _colY;
      final baseDist = _colR + _colSpace;
      while (leaf != null) {
        final existingAttr = leaf.data!;
        final dx = (existingAttr.x - x).abs();
        final dy = (existingAttr.y - y).abs();
        final minDist = baseDist + existingAttr.maxSide * 0.5;

        if (dx <= minDist &&
            dy <= minDist &&
            dx * dx + dy * dy < minDist * minDist) {
          _collisionFound = true;
          return VisitResult.stop;
        }
        leaf = leaf.next;
      }
      return VisitResult.skipChildren;
    }
    return VisitResult.continueVisit;
  }
}
