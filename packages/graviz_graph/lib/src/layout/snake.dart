import 'dart:math' as math;

import 'package:flutter/painting.dart'
    show Alignment, EdgeInsets, Rect, Size, TextDirection, VerticalDirection;
import 'package:graviz/graviz.dart';

import '../core/runtime.dart';
import '../core/static_layout.dart';

/// 蛇形布局的视图填充方式 仅调整节点中心距，保留节点尺寸
enum SnakeFitMode {
  /// 指定间距的轴保持固定，未指定间距的轴铺满视图
  auto,

  /// 分别铺满宽和高
  stretch,

  /// 铺满宽度，保持行间距
  fitWidth,

  /// 铺满高度，保持列间距
  fitHeight,

  /// 按相同比例缩放行、列中心距，使布局尽可能大且完整可见
  contain,

  /// 保持行、列间距
  none,
}

/// 末行未排满时，相对于该行行进方向的对齐方式
enum SnakeLastRowAlign {
  /// 从上一行的终点换行，保持转弯处的连线垂直
  start,

  /// 居中排列
  center,

  /// 靠该行的终点排列
  end,

  /// 均匀铺满整行 只有一个节点时与 [start] 相同
  spaceBetween,
}

/// 按可见节点的顺序逐行往返排列，可通过 [sort] 自定义顺序
///
/// 默认每行 5 个节点，首行从左到右，下一行从右到左
/// 连线沿用图中的边，按顺序连接相邻节点即可形成连续的蛇形路径
/// 所有行列使用统一的单元格尺寸，按最大节点宽、高计算，
/// [nodeSpaceFun] 返回每个节点四周额外预留的空间
class GSnakeLayout<V, E> extends RectStaticGraphLayout<V, E> {
  /// 每行最多容纳的节点数 传入 null 时根据可用宽度、节点尺寸和列间距自动换行
  final int? nodesPerRow;

  /// 相邻行的单元格边缘间距，单位为逻辑像素 非填充轴默认 24
  final double? rowSpacing;

  /// 相邻列的单元格边缘间距，单位为逻辑像素 非填充轴默认 24
  final double? columnSpacing;

  final TextDirection firstRowDirection;
  final VerticalDirection verticalDirection;
  final SnakeFitMode fitMode;
  final SnakeLastRowAlign lastRowAlignment;
  final EdgeInsets padding;

  /// 布局整体在扣除 [padding] 后的区域内的对齐方式
  final Alignment alignment;

  /// 填充时保证中心距至少为单元格尺寸 空间不足时允许超出视图
  final bool preventOverlap;

  GSnakeLayout({
    this.nodesPerRow = 5,
    this.rowSpacing,
    this.columnSpacing,
    this.firstRowDirection = TextDirection.ltr,
    this.verticalDirection = VerticalDirection.down,
    this.fitMode = SnakeFitMode.auto,
    this.lastRowAlignment = SnakeLastRowAlign.start,
    this.padding = EdgeInsets.zero,
    this.alignment = Alignment.center,
    this.preventOverlap = false,
    super.nodeSizeFun,
    super.nodeSpaceFun,
    super.sort,
  }) {
    if (nodesPerRow != null && nodesPerRow! < 1) {
      throw ArgumentError.value(nodesPerRow, 'nodesPerRow', 'must be positive');
    }
    _checkSpacing(rowSpacing, 'rowSpacing');
    _checkSpacing(columnSpacing, 'columnSpacing');
    if (!padding.isNonNegative ||
        !padding.horizontal.isFinite ||
        !padding.vertical.isFinite) {
      throw ArgumentError.value(
        padding,
        'padding',
        'must be finite and non-negative',
      );
    }
    if (!alignment.x.isFinite || !alignment.y.isFinite) {
      throw ArgumentError.value(alignment, 'alignment', 'must be finite');
    }
  }

  static void _checkSpacing(double? value, String name) {
    if (value != null && (!value.isFinite || value < 0)) {
      throw ArgumentError.value(value, name, 'must be finite and non-negative');
    }
  }

  @override
  void onLayout(CoreMarkView view, GRectRuntime<V, E> layout, _) {
    final nodes = layout.vertexNodeMap.keys.toList();
    if (nodes.isEmpty) return;
    sortIfNeed(nodes);

    var cellWidth = 0.0;
    var cellHeight = 0.0;
    for (final node in nodes) {
      final attr = layout[node];
      final space = getNodeSpace(node);
      _checkSpacing(space, 'nodeSpaceFun');
      cellWidth = math.max(cellWidth, attr.width + 2 * space);
      cellHeight = math.max(cellHeight, attr.height + 2 * space);
    }

    final area = Rect.fromLTWH(
      padding.left,
      padding.top,
      math.max(0, view.width - padding.horizontal),
      math.max(0, view.height - padding.vertical),
    );
    final stepX = cellWidth + (columnSpacing ?? 24);
    final stepY = cellHeight + (rowSpacing ?? 24);
    final columns = math.min(
      nodes.length,
      nodesPerRow ?? _autoColumns(area.width, cellWidth, stepX, nodes.length),
    );
    final rows = (nodes.length + columns - 1) ~/ columns;
    final (dx, dy) = _resolveSteps(
      area.size,
      Size(cellWidth, cellHeight),
      columns,
      rows,
      stepX,
      stepY,
    );
    final grid = alignment.inscribe(
      Size(cellWidth + (columns - 1) * dx, cellHeight + (rows - 1) * dy),
      area,
    );
    final left = grid.left + cellWidth / 2;
    final top = grid.top + cellHeight / 2;

    for (var row = 0; row < rows; row++) {
      final start = row * columns;
      final count = math.min(columns, nodes.length - start);
      final rtl = row.isOdd != (firstRowDirection == TextDirection.rtl);
      final y =
          top +
          (verticalDirection == VerticalDirection.down ? row : rows - 1 - row) *
              dy;
      // 先沿行进方向确定逻辑列，再镜像到实际列，末行也从上一行的转弯侧开始
      final missing = columns - count;
      final shift = switch (lastRowAlignment) {
        SnakeLastRowAlign.center => missing / 2,
        SnakeLastRowAlign.end => missing.toDouble(),
        _ => 0.0,
      };
      final spread =
          lastRowAlignment == SnakeLastRowAlign.spaceBetween && count > 1;
      final stride = spread ? (columns - 1) / (count - 1) : 1.0;
      for (var i = 0; i < count; i++) {
        final col = shift + i * stride;
        layout[nodes[start + i]]
          ..x = left + (rtl ? columns - 1 - col : col) * dx
          ..y = y;
      }
    }
  }

  static int _autoColumns(
    double width,
    double cellWidth,
    double step,
    int count,
  ) {
    if (step == 0) return count;
    return (1 + (width - cellWidth) / step).clamp(1, count).floor();
  }

  (double, double) _resolveSteps(
    Size area,
    Size cell,
    int columns,
    int rows,
    double stepX,
    double stepY,
  ) {
    final minX = preventOverlap ? cell.width : 0.0;
    final minY = preventOverlap ? cell.height : 0.0;
    final fitX = columns > 1
        ? math.max(minX, (area.width - cell.width) / (columns - 1))
        : 0.0;
    final fitY = rows > 1
        ? math.max(minY, (area.height - cell.height) / (rows - 1))
        : 0.0;
    switch (fitMode) {
      case SnakeFitMode.auto:
        return (
          columnSpacing == null ? fitX : stepX,
          rowSpacing == null ? fitY : stepY,
        );
      case SnakeFitMode.stretch:
        return (fitX, fitY);
      case SnakeFitMode.fitWidth:
        return (fitX, stepY);
      case SnakeFitMode.fitHeight:
        return (stepX, fitY);
      case SnakeFitMode.none:
        return (stepX, stepY);
      case SnakeFitMode.contain:
        final sx = columns > 1 && stepX > 0 ? fitX / stepX : double.infinity;
        final sy = rows > 1 && stepY > 0 ? fitY / stepY : double.infinity;
        var scale = math.min(sx, sy);
        if (!scale.isFinite) return (0, 0);
        if (preventOverlap) {
          if (columns > 1 && stepX > 0) scale = math.max(scale, minX / stepX);
          if (rows > 1 && stepY > 0) scale = math.max(scale, minY / stepY);
        }
        return (stepX * scale, stepY * scale);
    }
  }
}
