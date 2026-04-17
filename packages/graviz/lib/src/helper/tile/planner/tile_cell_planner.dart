import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:graviz/graviz.dart';

const double _largePrimitiveRatio = 0.3;

/// 硬性瓦片数量上限
const int hardMaxTiles = 512;

/// 软上限
const int softMaxTiles = 300;

/// 单个 Cell 在内容区单方向上的最大占比
const double maxCellContentRatio = 0.15;

/// 单个 Cell 最好承载的数据量绝对上限
const int maxCellDataAbsolute = 60;

/// 小数据量优先使用单瓦片
const int smallDataSingleTileThreshold = 60;

/// TileCell规划器
/// 流程：收集统计 -> 生成元信息候选 -> 样本测量评分 -> 选择最低成本候选
final class TileCellPlanner {
  TileCellPlanner._();

  static TileMeta build(TileBuildContext context) {
    if (!TilePlanUtil.isUsableSize(context.contentSize) || context.dataCount <= 0 || context.elementRects.isEmpty) {
      return _result(context.contentSize, 1, 1);
    }
    if (context.dataCount <= smallDataSingleTileThreshold) {
      return _result(context.contentSize, 1, 1);
    }
    final stats = TilePlanStats.of(context);

    final candidates = <TileCandidate>[..._specialCandidates(context, stats), ..._rectGridCandidates(context, stats)];
    if (candidates.isEmpty) {
      return _result(context.contentSize, 1, 1);
    }

    final countBuffer = Int32List(hardMaxTiles);
    final scratchBuffer = Int32List(hardMaxTiles);
    final evaluated = <int>{};
    ScoredTileCandidate? best;

    void evaluate(TileCandidate candidate) {
      final key = (candidate.colCount << 16) | candidate.rowCount;
      if (!evaluated.add(key)) {
        return;
      }
      final measure = TilePlanUtil.measureUniformCandidate(
        context,
        candidate,
        countBuffer: countBuffer,
        scratchBuffer: scratchBuffer,
      );
      final cost = TilePlanUtil.candidateCost(context, stats, candidate, measure);
      final scored = ScoredTileCandidate(candidate: candidate, measure: measure, cost: cost);
      if (best == null || TilePlanUtil.compareScoredCandidate(scored, best!) < 0) {
        best = scored;
      }
    }

    for (final candidate in candidates) {
      evaluate(candidate);
    }

    // 对粗搜最优的均匀网格候选做 3x3 局部整数邻域微调，避免枚举 800+ 全量网格
    final winner = best;
    if (winner != null && TilePlanUtil.requiresDataLimit(context.markType)) {
      final content = context.contentSize;
      final minCols = TilePlanUtil.minSplitCount(content.width, largePrimitive: false);
      final minRows = TilePlanUtil.minSplitCount(content.height, largePrimitive: false);
      final baseCols = winner.candidate.colCount;
      final baseRows = winner.candidate.rowCount;
      for (var dc = -1; dc <= 1; dc++) {
        final cols = baseCols + dc;
        if (cols < minCols) continue;
        for (var dr = -1; dr <= 1; dr++) {
          if (dc == 0 && dr == 0) continue;
          final rows = baseRows + dr;
          if (rows < minRows || cols * rows > hardMaxTiles) continue;
          evaluate(_candidate(content, cols, rows, 'density-grid-${cols}x$rows'));
        }
      }
    }

    return _resultOf(context.contentSize, best!.candidate);
  }

  static TileMeta _resultOf(Size contentSize, TileCandidate candidate) {
    return _result(contentSize, candidate.colCount, candidate.rowCount);
  }

  static TileMeta _result(Size contentSize, int colCount, int rowCount) {
    final safeColCount = max(1, colCount);
    final safeRowCount = max(1, rowCount);
    return TileMeta(
      contentSize: contentSize,
      colCount: safeColCount,
      rowCount: safeRowCount,
      cellWidth: max(1, (contentSize.width / safeColCount).ceil()),
      cellHeight: max(1, (contentSize.height / safeRowCount).ceil()),
    );
  }
}

TileCandidate _candidate(Size contentSize, int colCount, int rowCount, String reason, {bool allowLargeCell = false}) {
  final safeColCount = max(1, colCount);
  final safeRowCount = max(1, rowCount);
  return TileCandidate(
    colCount: safeColCount,
    rowCount: safeRowCount,
    cellWidth: max(1, (contentSize.width / safeColCount).ceil()),
    cellHeight: max(1, (contentSize.height / safeRowCount).ceil()),
    reason: reason,
    allowLargeCell: allowLargeCell,
  );
}

/// 生成面向线/面/path 或大图元场景的低开销候选
///
/// 这些场景下单个图元可能跨越很大范围，过细切分会让同一图元被录制到多个 Picture
List<TileCandidate> _lowOverheadGridCandidates(TileBuildContext input, bool largePrimitive) {
  final content = input.contentSize;
  final minCols = TilePlanUtil.minSplitCount(content.width, largePrimitive: largePrimitive);
  final minRows = TilePlanUtil.minSplitCount(content.height, largePrimitive: largePrimitive);
  final target = max(1, (input.dataCount / 3000).ceil());
  final aspect = (content.width / max(1.0, content.height)).clamp(0.25, 4.0).toDouble();
  final targetCols = max(1, sqrt(target * aspect).round());
  final targetRows = max(1, (target / targetCols).ceil());
  final pairs = <({int cols, int rows})>{
    (cols: 1, rows: 1),
    (cols: 2, rows: 1),
    (cols: 1, rows: 2),
    (cols: 2, rows: 2),
    (cols: 4, rows: 2),
    (cols: 2, rows: 4),
    (cols: minCols, rows: minRows),
    (cols: max(minCols, targetCols), rows: max(minRows, targetRows)),
  };

  final result = <TileCandidate>[];
  for (final pair in pairs) {
    var cols = max(1, pair.cols);
    var rows = max(1, pair.rows);
    while (cols * rows > hardMaxTiles && cols > 1) {
      cols--;
    }
    while (cols * rows > hardMaxTiles && rows > 1) {
      rows--;
    }
    result.add(
      _candidate(
        content,
        cols,
        rows,
        'low-overhead-grid-${cols}x$rows',
        allowLargeCell: largePrimitive || cols < minCols || rows < minRows,
      ),
    );
  }
  return result;
}

/// 生成日历坐标候选
///
/// 以 CalendarCoordView 的行列和 cellWidth/cellHeight 为边界，避免瓦片切在日历格子中间
TileCandidate? _calendarCandidate(TileBuildContext input, TilePlanStats stats) {
  final coord = input.view.coord;
  if (coord is! CalendarCoordView ||
      coord.rowCount <= 0 ||
      coord.columnCount <= 0 ||
      coord.cellWidth <= 0 ||
      coord.cellHeight <= 0) {
    return null;
  }

  final maxCellW = input.contentSize.width * maxCellContentRatio;
  final maxCellH = input.contentSize.height * maxCellContentRatio;
  var groupCols = max(1, (maxCellW / coord.cellWidth).floor());
  var groupRows = max(1, (maxCellH / coord.cellHeight).floor());
  final target = max(1, (input.dataCount / TilePlanUtil.dataLimit(input.dataCount)).ceil());
  if ((coord.rowCount / groupRows).ceil() * (coord.columnCount / groupCols).ceil() > target) {
    final edge = max(1, sqrt((coord.rowCount * coord.columnCount) / target).floor());
    groupCols = min(max(1, edge), groupCols);
    groupRows = min(max(1, edge), groupRows);
  }

  var tileRows = (coord.rowCount / groupRows).ceil();
  var tileCols = (coord.columnCount / groupCols).ceil();
  while (tileRows * tileCols > hardMaxTiles) {
    if (tileCols >= tileRows) {
      groupCols++;
    } else {
      groupRows++;
    }
    tileRows = (coord.rowCount / groupRows).ceil();
    tileCols = (coord.columnCount / groupCols).ceil();
  }

  return _candidate(input.contentSize, tileCols, tileRows, 'calendar-native-grid');
}

/// 生成极坐标候选
///
/// 极坐标也只返回元信息，后续绘制仍按统一矩形网格构建 TileCell
TileCandidate? _polarCandidate(TileBuildContext input) {
  final coord = input.view.coord;
  if (coord is! PolarCoordView || coord.radius.outer <= 0 || coord.sweepAngle.radians.abs() <= 0) {
    return null;
  }
  final target = max(1, (input.dataCount / TilePlanUtil.dataLimit(input.dataCount)).ceil());
  final sweepRatio = (coord.sweepAngle.radians.abs() / (pi * 2)).clamp(0.25, 1.0).toDouble();
  var sectorCount = max(1, min(48, sqrt(target / sweepRatio).ceil()));
  var ringCount = max(1, min(16, (target / sectorCount).ceil()));
  while (ringCount * sectorCount > hardMaxTiles && sectorCount > 1) {
    sectorCount--;
  }
  while (ringCount * sectorCount > hardMaxTiles && ringCount > 1) {
    ringCount--;
  }

  return _candidate(input.contentSize, sectorCount, ringCount, 'polar-native-grid');
}

/// 生成 BandScale 对齐候选
///
/// 如果只有一个方向是 band，另一个方向退回到满足 15% 规则的均匀切分
TileCandidate? bandCandidate(TileBuildContext input, TilePlanStats stats) {
  if (input.markType.dimension != 2) return null;
  final xs = _partitionsFromBand(input.view.scaleOf(input.view.mark, Dim.x), input.contentSize.width);
  final ys = _partitionsFromBand(input.view.scaleOf(input.view.mark, Dim.y), input.contentSize.height);
  if (xs.isEmpty && ys.isEmpty) return null;

  var xPartitions = xs.isEmpty
      ? TilePlanUtil.uniformPartitions(
          input.contentSize.width,
          TilePlanUtil.minSplitCount(input.contentSize.width, largePrimitive: false),
        )
      : xs;
  var yPartitions = ys.isEmpty
      ? TilePlanUtil.uniformPartitions(
          input.contentSize.height,
          TilePlanUtil.minSplitCount(input.contentSize.height, largePrimitive: false),
        )
      : ys;

  while (xPartitions.length * yPartitions.length > hardMaxTiles) {
    if (xPartitions.length >= yPartitions.length && xPartitions.length > 1) {
      xPartitions = TilePlanUtil.mergePartitions(xPartitions);
    } else if (yPartitions.length > 1) {
      yPartitions = TilePlanUtil.mergePartitions(yPartitions);
    } else {
      break;
    }
  }

  return _candidate(input.contentSize, xPartitions.length, yPartitions.length, 'band-aligned-grid');
}

/// 生成坐标系或尺度相关的专用候选
///
/// 专用候选仍会进入统一评分，不会直接绕过数量、密度和重复录制约束
List<TileCandidate> _specialCandidates(TileBuildContext input, TilePlanStats stats) {
  final result = <TileCandidate>[];
  final calendar = _calendarCandidate(input, stats);
  if (calendar != null) result.add(calendar);
  final polar = _polarCandidate(input);
  if (polar != null) result.add(polar);
  final band = bandCandidate(input, stats);
  if (band != null) result.add(band);
  return result;
}

/// 生成矩形网格候选
///
/// 点状和柱状等需要密度保护的图元会从 7x7 起枚举到 512 上限
/// 线/面/path 则走低开销候选，优先减少重复录制
List<TileCandidate> _rectGridCandidates(TileBuildContext input, TilePlanStats stats) {
  final content = input.contentSize;
  final largePrimitive = _hasLargePrimitive(input, stats);
  final dataLimitRequired = TilePlanUtil.requiresDataLimit(input.markType);
  if (!dataLimitRequired) {
    return _lowOverheadGridCandidates(input, largePrimitive);
  }

  final minCols = TilePlanUtil.minSplitCount(content.width, largePrimitive: false);
  final minRows = TilePlanUtil.minSplitCount(content.height, largePrimitive: false);
  final maxCols = max(minCols, hardMaxTiles ~/ minRows);
  final maxRowsLimit = max(minRows, hardMaxTiles ~/ minCols);
  final colSamples = _geometricSplits(minCols, maxCols);
  final rowSamples = _geometricSplits(minRows, maxRowsLimit);

  final pairs = <int>{};
  final candidates = <TileCandidate>[];
  void addPair(int cols, int rows) {
    if (cols < minCols || rows < minRows || cols * rows > hardMaxTiles) return;
    if (pairs.add((cols << 16) | rows)) {
      candidates.add(_candidate(content, cols, rows, 'density-grid-${cols}x$rows'));
    }
  }

  for (final cols in colSamples) {
    final maxRows = hardMaxTiles ~/ cols;
    if (maxRows < minRows) continue;
    for (final rows in rowSamples) {
      if (rows <= maxRows) {
        addPair(cols, rows);
      }
    }
    addPair(cols, maxRows);
  }

  // 补充基于目标瓦片数与画布宽高比对齐的候选，覆盖均匀与轻度聚集分布
  final limit = max(1, TilePlanUtil.dataLimit(input.dataCount));
  final baseTarget = max(minCols * minRows, (input.dataCount / limit).ceil());
  final aspect = (content.width / max(1.0, content.height)).clamp(0.25, 4.0).toDouble();
  for (final factor in const [1.0, 1.5, 2.0, 3.0]) {
    final target = min(hardMaxTiles, (baseTarget * factor).ceil());
    final targetCols = sqrt(target * aspect).round().clamp(minCols, maxCols);
    final targetRows = (target / targetCols).ceil().clamp(minRows, hardMaxTiles ~/ targetCols);
    addPair(targetCols, targetRows);
  }
  return candidates;
}

List<int> _geometricSplits(int minSplit, int maxSplit) {
  final values = <int>[minSplit];
  var current = minSplit;
  while (current < maxSplit) {
    final next = max(current + 1, (current * 1.4).round());
    if (next >= maxSplit) {
      values.add(maxSplit);
      break;
    }
    values.add(next);
    current = next;
  }
  return values;
}

/// 判断图元尺寸是否足以触发大图元保护
bool _hasLargePrimitive(TileBuildContext input, TilePlanStats stats) {
  final content = input.contentSize;
  if (TilePlanUtil.isLineLikeMark(input.markType)) return true;
  return stats.primitiveStats.p95Width > content.width * maxCellContentRatio * _largePrimitiveRatio ||
      stats.primitiveStats.p95Height > content.height * maxCellContentRatio * _largePrimitiveRatio;
}

/// 从 BandScale 的 band range 中提取瓦片切分
///
/// 单个分区不会主动超过 15% 内容宽高，除非单个 band 本身已经更大
List<DoubleRange> _partitionsFromBand(Scale? scale, double length) {
  if (scale == null || scale is! BandScale || length <= 0) return const [];
  final bands = ScaleAdapter.bandsOf(scale);
  if (bands.isEmpty) return const [];

  final maxSize = length * maxCellContentRatio;
  final partitions = <DoubleRange>[];
  double? start;
  double end = 0;
  for (final band in bands) {
    final bandStart = band.start * length;
    final bandEnd = band.end * length;
    start ??= bandStart;
    if (bandEnd - start > maxSize && end > start) {
      partitions.add(DoubleRange(start, end));
      start = bandStart;
    }
    end = bandEnd;
  }
  if (start != null) {
    partitions.add(DoubleRange(start, end));
  }
  return partitions;
}
