import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

final class TileMeta {
  final Size contentSize;
  final int colCount;
  final int rowCount;
  final int cellWidth;
  final int cellHeight;

  late final _contentWidth = math.max(1.0, contentSize.width);
  late final _contentHeight = math.max(1.0, contentSize.height);

  late final int _contentPixelWidth = _contentWidth.ceil();
  late final int _contentPixelHeight = _contentHeight.ceil();

  late final _invCellWidth = 1.0 / cellWidth;
  late final _invCellHeight = 1.0 / cellHeight;

  late final List<TileCell> cellList = _buildCells();

  late final Size tileSize = Size(cellWidth.toDouble(), cellHeight.toDouble());

  TileMeta({
    required this.contentSize,
    required this.colCount,
    required this.rowCount,
    required this.cellWidth,
    required this.cellHeight,
  }) {
    checkArgs(colCount > 0);
    checkArgs(rowCount > 0);
    checkArgs(cellWidth > 0);
    checkArgs(cellHeight > 0);
  }

  int get allTileCount => colCount * rowCount;

  int get allCount => allTileCount;

  List<TileCell> search(Rect rect) => searchInto(rect, <TileCell>[]);

  List<TileCell> searchInto(Rect rect, List<TileCell> result) {
    result.clear();
    visit(rect, (cell) {
      result.add(cell);
    });
    return result;
  }

  /// 如果你只是遍历结果，不一定需要返回 List，可以用这个方法进一步减少分配
  void visit(Rect rect, void Function(TileCell cell) visitor) {
    if (rect.isEmpty || !rect.isFinite) {
      return;
    }

    final left = rect.left;
    final top = rect.top;
    final right = rect.right;
    final bottom = rect.bottom;

    if (right <= 0 || bottom <= 0 || left >= _contentWidth || top >= _contentHeight) {
      return;
    }

    final clippedLeft = left <= 0 ? 0.0 : left;
    final clippedTop = top <= 0 ? 0.0 : top;
    final clippedRight = right >= _contentWidth ? _contentWidth : right;
    final clippedBottom = bottom >= _contentHeight ? _contentHeight : bottom;
    final colStart = _startIndex(clippedLeft, _invCellWidth, colCount);
    final colEnd = _endIndex(clippedRight, _invCellWidth, colCount);
    final rowStart = _startIndex(clippedTop, _invCellHeight, rowCount);
    final rowEnd = _endIndex(clippedBottom, _invCellHeight, rowCount);

    if (colStart > colEnd || rowStart > rowEnd) {
      return;
    }

    for (var row = rowStart; row <= rowEnd; row++) {
      var index = row * colCount + colStart;

      for (var col = colStart; col <= colEnd; col++, index++) {
        final cell = cellList[index];
        if (cell.right > left && cell.left < right && cell.bottom > top && cell.top < bottom) {
          visitor(cell);
        }
      }
    }
  }

  int _startIndex(double value, double invCellSize, int count) {
    final index = (value * invCellSize).floor();

    if (index <= 0) return 0;

    final maxIndex = count - 1;
    if (index >= maxIndex) return maxIndex;

    return index;
  }

  /// right / bottom 是矩形的开区间边界
  /// 例如 cellWidth = 100
  /// rect.right == 100 时，只命中 col 0，不应该命中 col 1
  int _endIndex(double exclusiveEnd, double invCellSize, int count) {
    final index = (exclusiveEnd * invCellSize).ceil() - 1;

    if (index <= 0) return 0;

    final maxIndex = count - 1;
    if (index >= maxIndex) return maxIndex;

    return index;
  }

  List<TileCell> _buildCells() {
    return List<TileCell>.generate(allTileCount, (index) {
      final row = index ~/ colCount;
      final col = index - row * colCount;

      final left = col * cellWidth;
      final top = row * cellHeight;

      final right = col == colCount - 1 ? _contentPixelWidth : math.min(_contentPixelWidth, left + cellWidth);

      final bottom = row == rowCount - 1 ? _contentPixelHeight : math.min(_contentPixelHeight, top + cellHeight);

      return TileCell(
        index: index,
        row: row,
        allRow: rowCount,
        col: col,
        allCol: colCount,
        left: left,
        top: top,
        width: math.max(1, right - left),
        height: math.max(1, bottom - top),
      );
    }, growable: false);
  }
}
