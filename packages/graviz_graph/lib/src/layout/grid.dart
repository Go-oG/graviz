import 'dart:math' as m;

import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

/// 网格布局
class GraphGridLayout<V, E> extends RectStaticGraphLayout<V, E> {
  /// 左上角开始位置
  final List<Num> begin;

  ///是否充满画布
  final bool fullCanvas;

  /// 指定固定的行列限制
  final int? rows;
  final int? cols;

  /// 是否防止重叠(当为true时，会使用nodeSize进行碰撞检查)
  final bool preventOverlap;

  /// 位置函数(可用于固定位置，返回 null 代表自动排布)
  final Fun4<Vertex<V>, int, int, Cell?>? positionFun;

  GraphGridLayout({
    this.rows,
    this.cols,
    this.begin = const [Num.zero, Num.zero],
    this.fullCanvas = true,
    this.preventOverlap = false,
    this.positionFun,
    super.nodeSizeFun,
    super.nodeSpaceFun,
    super.sort,
  });

  @override
  bool get isDynamicLayout => false;

  @override
  void onLayout(CoreMarkView view, GRectRuntime<V, E> layout, _) {
    double width = view.width;
    double height = view.height;

    final layoutVertices = layout.vertexList;
    final nodeCount = layoutVertices.length;

    final double startX = begin[0].resolve(width).toDouble();
    final double startY = begin[1].resolve(height).toDouble();

    if (nodeCount == 0) return;

    if (nodeCount == 1) {
      final lr = layout[layoutVertices.first];
      lr.x = startX;
      lr.y = startY;
      return;
    }
    sortIfNeed(layoutVertices);

    final metrics = _calculateMetrics(
      nodeCount,
      width,
      height,
      layout,
      layoutVertices,
    );

    // 预处理固定位置 index = row * cols + col
    final int totalCells = metrics.rows * metrics.cols;
    final List<bool> occupied = List.filled(totalCells, false);
    final Map<Vertex<V>, Cell> fixedPositions = {};

    if (positionFun != null) {
      for (var node in layoutVertices) {
        Cell? cell = positionFun!.call(node, metrics.rows, metrics.cols);
        if (cell != null) {
          int r = cell.row.clamp(0, metrics.rows - 1);
          int c = cell.col.clamp(0, metrics.cols - 1);
          int index = r * metrics.cols + c;
          if (index < totalCells) {
            occupied[index] = true;
            fixedPositions[node] = Cell(r, c);
          }
        }
      }
    }

    int curScanIndex = 0;
    for (var node in layoutVertices) {
      int row, col;
      if (fixedPositions.containsKey(node)) {
        final cell = fixedPositions[node]!;
        row = cell.row;
        col = cell.col;
      } else {
        while (curScanIndex < totalCells && occupied[curScanIndex]) {
          curScanIndex++;
        }

        if (curScanIndex < totalCells) {
          row = curScanIndex ~/ metrics.cols;
          col = curScanIndex % metrics.cols;
          occupied[curScanIndex] = true;
        } else {
          row = metrics.rows - 1;
          col = metrics.cols - 1;
        }
      }
      final nodeAttr = layout[node];
      nodeAttr.x = startX + (col * metrics.cellWidth) + (metrics.cellWidth / 2);
      nodeAttr.y =
          startY + (row * metrics.cellHeight) + (metrics.cellHeight / 2);
    }
  }

  _GridMetrics _calculateMetrics(
    int nodeCount,
    double width,
    double height,
    GRectRuntime<V, E> layout,
    List<Vertex<V>> vertices,
  ) {
    int r = rows ?? 0;
    int c = cols ?? 0;

    if (r > 0 && c > 0) {
      // do nothing, use r and c
    } else if (r > 0) {
      c = (nodeCount / r).ceil();
    } else if (c > 0) {
      r = (nodeCount / c).ceil();
    } else {
      double aspectRatio = (width <= 0 || height <= 0) ? 1.0 : width / height;
      r = m.sqrt(nodeCount * (1 / aspectRatio)).round();
      if (r <= 0) r = 1;
      c = (nodeCount / r).ceil();
    }

    if (r <= 0) {
      r = 1;
    }
    if (c <= 0) {
      c = 1;
    }

    while (r * c < nodeCount) {
      if (width / c < height / r) {
        r++;
      } else {
        c++;
      }
    }

    double cellW = (width / c);
    double cellH = (height / r);

    if (!fullCanvas || preventOverlap || nodeSpaceFun != null) {
      double maxNodeW = 0;
      double maxNodeH = 0;

      Fun2<Vertex<V>, double> spaceFun = nodeSpaceFun ?? (a) => 10;

      for (var node in vertices) {
        final attr = layout[node];
        double padding = spaceFun(node);
        maxNodeW = m.max(maxNodeW, attr.width + padding);
        maxNodeH = m.max(maxNodeH, attr.height + padding);
      }

      if (!fullCanvas) {
        cellW = maxNodeW;
        cellH = maxNodeH;
      } else if (preventOverlap) {
        cellW = m.max(cellW, maxNodeW);
        cellH = m.max(cellH, maxNodeH);
      }
    }

    return _GridMetrics(r, c, cellW, cellH);
  }
}

class _GridMetrics {
  final int rows;
  final int cols;
  final double cellWidth;
  final double cellHeight;

  const _GridMetrics(this.rows, this.cols, this.cellWidth, this.cellHeight);
}
