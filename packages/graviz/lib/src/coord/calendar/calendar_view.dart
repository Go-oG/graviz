import 'dart:ui';

import 'package:flutter/painting.dart' show Alignment;
import 'package:graviz/graviz.dart';
import 'package:graviz/src/coord/window_zoom.dart';

class CalendarCoordView extends CoordView<Calendar> with WindowZoom<Calendar> {
  Map<String, _CellNode> _nodeMap = {};
  List<_CellNode> _orderedNodes = const [];
  List<_CellNode?> _gridNodes = const [];
  late DateTime _startTime = DateTime.now();
  late DateTime _endTime = DateTime.now();
  double cellWidth = 0;
  double cellHeight = 0;
  int _rowCount = 0;
  int _columnCount = 0;

  CalendarCoordView(super.context, super.props);

  @override
  void onLayout(LayoutReason reason, bool changed, Rect bounds) {
    windowBox = Rect.fromLTWH(0, 0, width, height);

    final pair = _adjustTime(coord.range.first, coord.range.second);
    _startTime = pair.first;
    _endTime = pair.second;

    // 以 timeList 为准，避免 computeDayDiff / includeEnd 不一致
    final timeList = _startTime.rangeTo(_endTime, include: true, unit: TimeUnit.day);
    final total = timeList.length;
    if (total <= 0) {
      _nodeMap = {};
      _orderedNodes = const [];
      _gridNodes = const [];
      _rowCount = 0;
      _columnCount = 0;
      cellWidth = 0;
      cellHeight = 0;
      viewport.batch(() {
        xViewPort.setViewSize(_safeViewportSize(width));
        yViewPort.setViewSize(_safeViewportSize(height));
        xViewPort.setMaxZoom(1);
        yViewPort.setMaxZoom(1);
        xViewPort.reset();
        yViewPort.reset();
      });
      super.onLayout(reason, changed, bounds);
      return;
    }

    // 计算行列
    const int weekLen = 7;
    final int mainCount = (total + weekLen - 1) ~/ weekLen; // 向上取整
    _rowCount = coord.axis == AxisDir.vertical ? mainCount : weekLen;
    _columnCount = coord.axis == AxisDir.vertical ? weekLen : mainCount;

    _nodeMap = <String, _CellNode>{};
    int rowIndex = 0;
    int columnIndex = 0;
    for (final time in timeList) {
      _nodeMap[key(time)] = _CellNode(time, rowIndex, columnIndex);
      if (coord.axis == AxisDir.vertical) {
        columnIndex++;
        if (columnIndex >= weekLen) {
          columnIndex = 0;
          rowIndex++;
        }
      } else {
        rowIndex++;
        if (rowIndex >= weekLen) {
          rowIndex = 0;
          columnIndex++;
        }
      }
    }

    // 计算内容宽高（content size）
    double contentW = width;
    double contentH = height;

    // cellSize 语义：若指定则优先使用，content 可能大于 view
    if (coord.cellSize.isNotEmpty) {
      if (coord.cellSize.length == 1) {
        final s = coord.cellSize[0];
        if (s != null) {
          contentW = _columnCount * s;
          contentH = _rowCount * s;
        }
      } else {
        final w = coord.cellSize[0];
        final h = coord.cellSize[1];
        if (w != null) contentW = _columnCount * w;
        if (h != null) contentH = _rowCount * h;
      }
    }

    cellWidth = contentW / _columnCount;
    cellHeight = contentH / _rowCount;

    // node rect
    _nodeMap.forEach((_, node) {
      final left = node.col * cellWidth;
      final top = node.row * cellHeight;
      node.rect = Rect.fromLTWH(left, top, cellWidth, cellHeight);
    });

    // 移除范围外的数据（注意：nodeMap 里 timeList 本来就包含 adjust 后范围，
    // 这里移除的是原始 coord.range 外部分，合理）
    _nodeMap.removeWhere((_, node) {
      return node.date.isAfterDay(coord.range.second) || node.date.isBeforeDay(coord.range.first);
    });

    // 缓存按日期有序的节点列表与 (row, col) 网格索引，避免 onPixelOf 与 _dateAtLocal 重复构表/遍历
    _orderedNodes = _nodeMap.values.toList(growable: false);
    final grid = List<_CellNode?>.filled(_rowCount * _columnCount, null);
    for (final node in _orderedNodes) {
      final idx = node.row * _columnCount + node.col;
      if (idx >= 0 && idx < grid.length) {
        grid[idx] = node;
      }
    }
    _gridNodes = grid;

    _syncContentViewport(contentW, contentH);
    super.onLayout(reason, changed, bounds);
  }

  @override
  void onDraw(Canvas2 canvas) => paintWindow(canvas, () => _drawGrid(canvas));

  void _drawGrid(Canvas2 canvas) {
    if (coord.gridLineStyle != null) {
      final style = coord.gridLineStyle!;
      if (style.canDrawStroke) {
        final paint = style.asPaint(true);
        List<Offset> pointList = [];
        for (int i = 0; i <= columnCount; i++) {
          final x = xViewPort.contentToView(i * cellWidth);
          Offset o1 = Offset(x, yViewPort.contentToView(0));
          Offset o2 = Offset(x, yViewPort.contentToView(rowCount * cellHeight));
          pointList.add(o1);
          pointList.add(o2);
        }
        for (int i = 0; i <= rowCount; i++) {
          final y = yViewPort.contentToView(i * cellHeight);
          Offset o1 = Offset(xViewPort.contentToView(0), y);
          Offset o2 = Offset(xViewPort.contentToView(columnCount * cellWidth), y);
          pointList.add(o1);
          pointList.add(o2);
        }
        canvas.drawPoints(PointMode.lines, pointList, paint);
      }
    }

    final borderStyle = coord.borderStyle;
    if (borderStyle != null && borderStyle.canDrawStroke) {
      final paint = borderStyle.asPaint(true);
      final first = coord.range.first.startOf(TimeUnit.month);
      final diff = first.diff(coord.range.second, TimeUnit.month);
      for (int i = 0; i <= diff; i++) {
        final monthStart = DateTime(first.year, first.month + i, 1);
        final t1 = monthStart.isBeforeDay(coord.range.first) ? coord.range.first : monthStart;
        final monthEnd = monthStart.endOf(TimeUnit.month);
        final t2 = monthEnd.isAfterDay(coord.range.second) ? coord.range.second : monthEnd;
        List<Offset> vertexList = getDateRangePolygon(t1, t2);
        if (vertexList.isEmpty) {
          continue;
        }
        final viewVertexList = vertexList.map(_contentToView).toList();
        viewVertexList.add(viewVertexList.first);
        canvas.drawPoints(PointMode.polygon, viewVertexList, paint);
      }
    }
  }

  List<Offset> getMonthPolygon(int year, int month) {
    DateTime? startDate = findMinDate(year, month);
    DateTime? endDate = findMaxDate(year, month);
    if (endDate == null || startDate == null) {
      throw ChartError('在给定的年月中无法找到对应数据');
    }
    return getDateRangePolygon(startDate, endDate);
  }

  List<Offset> getDateRangePolygon(DateTime start, DateTime end) {
    if (start.isAfter(end)) {
      var t = end;
      end = start;
      start = t;
    }
    _CellNode? startNode = _nodeMap[key(start)];
    _CellNode? endNode = _nodeMap[key(end)];
    if (startNode == null || endNode == null) {
      throw ChartError('给定的时间必须在时间范围以内');
    }
    List<Offset> offsetList = [];
    if (coord.axis == AxisDir.vertical) {
      offsetList.add(startNode.rect.topLeft);
      offsetList.add(startNode.rect.topRight);
      if (startNode.col != columnCount - 1) {
        Offset offset = startNode.rect.topRight;
        offset = offset.translate(cellWidth * (columnCount - startNode.col - 1), 0);
        offsetList.add(offset);
      }
      offsetList.add(Offset(offsetList.last.dx, endNode.rect.topRight.dy));
      offsetList.add(endNode.rect.topLeft);
      offsetList.add(endNode.rect.bottomLeft);
      if (endNode.col != 0) {
        Offset offset = endNode.rect.bottomLeft;
        offset = offset.translate(-cellWidth * endNode.col, 0);
        offsetList.add(offset);
      }
      offsetList.add(Offset(offsetList.last.dx, startNode.rect.bottomLeft.dy));
    } else {
      offsetList.add(startNode.rect.topLeft);
      offsetList.add(startNode.rect.topRight);
      if (startNode.row != 0) {
        Offset offset = startNode.rect.topRight;
        offset = offset.translate(0, cellHeight * startNode.row);
        offsetList.add(offset);
      }
      offsetList.add(Offset(endNode.rect.topRight.dx, offsetList.last.dy));
      offsetList.add(endNode.rect.bottomRight);
      if (endNode.row != rowCount - 1) {
        offsetList.add(endNode.rect.bottomLeft);
        offsetList.add(Offset(offsetList.last.dx, endNode.rect.bottom + (rowCount - endNode.row - 1) * cellHeight));
      }
      offsetList.add(Offset(startNode.rect.bottomLeft.dx, offsetList.last.dy));
    }
    return offsetList;
  }

  Offset _contentToView(Offset offset) {
    return Offset(xViewPort.contentToView(offset.dx), yViewPort.contentToView(offset.dy));
  }

  double _safeViewportSize(double value) {
    if (value > 0 && value.isFinite) {
      return value;
    }
    return _calendarMinViewportSize;
  }

  void _syncContentViewport(double contentW, double contentH) {
    final viewW = _safeViewportSize(width);
    final viewH = _safeViewportSize(height);
    final xZoom = (contentW / viewW).clamp(1.0, double.infinity).toDouble();
    final yZoom = (contentH / viewH).clamp(1.0, double.infinity).toDouble();

    viewport.batch(() {
      xViewPort.setViewSize(viewW);
      yViewPort.setViewSize(viewH);
      xViewPort.setMaxZoom(xZoom);
      yViewPort.setMaxZoom(yZoom);
      if (!xViewPort.zoom.equal(xZoom)) {
        xViewPort.reset(zoom: xZoom, scroll: xViewPort.scroll);
      }
      if (!yViewPort.zoom.equal(yZoom)) {
        yViewPort.reset(zoom: yZoom, scroll: yViewPort.scroll);
      }
    });
  }

  DateTime? findMinDate(int year, int month) {
    DateTime? start;
    _nodeMap.forEach((key, value) {
      if (value.date.year == year && value.date.month == month) {
        if (start == null) {
          start = value.date;
        } else {
          if (value.date.isBeforeDay(start!)) {
            start = value.date;
          }
        }
      }
    });
    return start;
  }

  DateTime? findMaxDate(int year, int month) {
    DateTime? end;
    _nodeMap.forEach((key, value) {
      if (value.date.year == year && value.date.month == month) {
        if (end == null) {
          end = value.date;
        } else {
          if (value.date.isAfterDay(end!)) {
            end = value.date;
          }
        }
      }
    });
    return end;
  }

  Pair<DateTime, DateTime> _adjustTime(DateTime start, DateTime end) {
    final DateTime monthFirst = start.startOf(TimeUnit.month);
    final DateTime monthEnd = end.endOf(TimeUnit.month);
    final int monthFirstWeek = monthFirst.weekday == 7 ? 0 : monthFirst.weekday;
    final int monthEndWeek = monthEnd.weekday == 7 ? 0 : monthEnd.weekday;

    DateTime startDateTime;
    DateTime endDateTime;
    if (coord.sunFirst) {
      if (monthFirstWeek == 0) {
        startDateTime = monthFirst;
      } else {
        startDateTime = monthFirst.subtract(Duration(days: monthFirstWeek));
      }
      if (monthEndWeek == 6) {
        endDateTime = monthEnd;
      } else {
        endDateTime = monthEnd.add(Duration(days: 6 - monthEndWeek));
      }
    } else {
      if (monthFirstWeek == 1) {
        startDateTime = monthFirst;
      } else {
        int week = monthFirstWeek == 0 ? 7 : monthFirstWeek;
        startDateTime = monthFirst.subtract(Duration(days: week - 1));
      }
      if (monthEndWeek == 0) {
        endDateTime = monthEnd;
      } else {
        int week = monthEndWeek == 0 ? 7 : monthEndWeek;
        endDateTime = monthEnd.add(Duration(days: 7 - week));
      }
    }
    return Pair(startDateTime, endDateTime);
  }

  String key(DateTime time) {
    int year = time.year;
    int month = time.month;
    int day = time.day;
    return '$year${month.padLeft(2)}${day.padLeft(2)}';
  }

  Size get cellSize => Size(cellWidth, cellHeight);

  int get columnCount => _columnCount;

  int get rowCount => _rowCount;

  bool inRange(DateTime time) {
    return _nodeMap[key(time)] != null;
  }

  Rect convert2(DateTime time) {
    time = time.startOf(TimeUnit.day);
    var node = _nodeMap[key(time)];
    if (node == null) {
      throw ChartError('当前给定的日期不在范围内');
    }
    return node.rect;
  }

  @override
  AxisView<CoordView<Coord>> onBuildAxisView(ScaleBinding binding) =>
      NoneAxisView(context, this, binding, dim: AxisDim.x);

  @override
  Boundary get paintBoundary => RectBoundary.fromLTWH(0, 0, xViewPort.contentLength, yViewPort.contentLength);

  @override
  double onPixelOf(ScaleBinding? binding, Normalized normalizedV) {
    final nodes = _orderedNodes;
    if (nodes.isEmpty) return 0;
    if (!normalizedV.isFinite) normalizedV = const Normalized(0);
    final int idx = (normalizedV * (nodes.length - 1)).round().clamp(0, nodes.length - 1);
    final rect = nodes[idx].rect;

    if (binding?.isXPos == true) return rect.center.dx;
    return rect.center.dy;
  }

  @override
  List<IndicatorItem> buildIndicatorItems(IndicatorContext ctx, List<IndicatorValue> values) {
    if (cellWidth <= 0 || cellHeight <= 0) {
      return const [];
    }
    final value = values.firstOrNull;
    final cell = _cellRectOf(ctx.resolvedLocal);
    if (value == null || !value.visible || cell == null) {
      return const [];
    }

    final text = formatIndicatorText(value, ctx);
    return [
      IndicatorItem(
        kind: value.kind,
        visible: true,
        shapes: [
          StyledShape(
            shape: RectShape.fromRect(cell, dash: ctx.config.dash),
            style: _cellIndicatorStyle(ctx.config.style),
          ),
        ],
        labels: text == null
            ? const []
            : [
                buildIndicatorText(
                  text,
                  cell.bottomCenter,
                  ctx.config.label,
                  labelAlign: ctx.config.labelAlign,
                  autoAlign: Alignment.topCenter,
                ),
              ],
      ),
    ];
  }

  @override
  Size get contentSize => Size(xViewPort.contentLength, yViewPort.contentLength);

  @override
  List<IndicatorValue> resolveIndicatorValues(IndicatorContext ctx) {
    return [
      IndicatorValue(
        kind: coord.axis == AxisDir.vertical ? AxisDim.y : AxisDim.x,
        value: coord.axis == AxisDir.vertical ? ctx.resolvedNormalized.dy : ctx.resolvedNormalized.dx,
      ),
    ];
  }

  @override
  String? formatIndicatorText(IndicatorValue value, IndicatorContext ctx) {
    final date = _dateAtLocal(ctx.resolvedLocal);
    if (date == null) {
      return null;
    }
    return '${date.year}-${date.month.padLeft(2)}-${date.day.padLeft(2)}';
  }

  Rect? _cellRectOf(Offset local) {
    if (cellWidth <= 0 || cellHeight <= 0 || _rowCount <= 0 || _columnCount <= 0) {
      return null;
    }
    final contentX = xViewPort.viewToContent(local.dx);
    final contentY = yViewPort.viewToContent(local.dy);
    final column = (contentX / cellWidth).floor().clamp(0, _columnCount - 1);
    final row = (contentY / cellHeight).floor().clamp(0, _rowCount - 1);
    return Rect.fromLTWH(
      xViewPort.contentToView(column * cellWidth),
      yViewPort.contentToView(row * cellHeight),
      cellWidth,
      cellHeight,
    );
  }

  DateTime? _dateAtLocal(Offset local) {
    if (cellWidth <= 0 || cellHeight <= 0 || _rowCount <= 0 || _columnCount <= 0) {
      return null;
    }
    final contentX = xViewPort.viewToContent(local.dx);
    final contentY = yViewPort.viewToContent(local.dy);
    final column = (contentX / cellWidth).floor().clamp(0, _columnCount - 1);
    final row = (contentY / cellHeight).floor().clamp(0, _rowCount - 1);
    final idx = row * _columnCount + column;
    if (idx >= 0 && idx < _gridNodes.length) {
      return _gridNodes[idx]?.date;
    }
    return null;
  }

  PaintStyle _cellIndicatorStyle(PaintStyle style) {
    if (style.canDraw) {
      return style;
    }
    return const PaintStyle.stroke(strokeColor: Color(0x801B1E23), strokeWidth: 1);
  }
}

const double _calendarMinViewportSize = 1;

class _CellNode extends Cell {
  final DateTime date;
  Rect rect = Rect.zero;

  _CellNode(this.date, int row, int column) : super(row, column);
}
