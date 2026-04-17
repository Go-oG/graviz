import 'dart:ui';

import 'package:graviz/graviz.dart';

final class TileCell {
  static const double defaultQueryPadding = 1;
  final int index;
  final int row;
  final int col;
  final int allRow;
  final int allCol;

  final int left;
  final int top;
  final int width;
  final int height;

  final Rect rect;

  late final Rect optClipRect;

  /// 查询边界比裁剪边界略大，避免大点、描边和 hover 放大时漏查相邻图元
  late final Boundary optQueryBoundary;

  TileCell({
    required this.index,
    required this.row,
    required this.col,
    required this.allCol,
    required this.allRow,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  }) : rect = Rect.fromLTWH(left.toDouble(), top.toDouble(), width.toDouble(), height.toDouble()) {
    const double clipPadding = 32;
    optClipRect = Rect.fromLTRB(
      col == 0 ? left - clipPadding : left.toDouble(),
      row == 0 ? top - clipPadding : top.toDouble(),
      col == allCol - 1 ? right + clipPadding : right.toDouble(),
      row == allRow - 1 ? bottom + clipPadding : bottom.toDouble(),
    );

    const qp = defaultQueryPadding;
    optQueryBoundary = RectBoundary(
      left: left.toDouble() - qp,
      top: top.toDouble() - qp,
      right: right.toDouble() + qp,
      bottom: bottom.toDouble() + qp,
    );
  }

  bool overlap(Rect dirty) => rect.overlaps(dirty);

  int get right => left + width;

  int get bottom => top + height;

  Boundary get asBoundary => RectBoundary(
    left: left.toDouble(),
    top: top.toDouble(),
    right: left + width.toDouble(),
    bottom: top + height.toDouble(),
  );

  @override
  String toString() {
    return 'TileCell{'
        'row: $row,'
        ' col: $col,'
        ' allRow: $allRow,'
        ' allCol: $allCol'
        ' rect: $rect'
        '}';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TileCell &&
          runtimeType == other.runtimeType &&
          row == other.row &&
          col == other.col &&
          allRow == other.allRow &&
          allCol == other.allCol &&
          left == other.left &&
          top == other.top &&
          width == other.width &&
          height == other.height;

  @override
  int get hashCode => Object.hash(row, col, allRow, allCol, left, top, width, height);
}
