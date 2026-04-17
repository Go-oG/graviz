import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:graviz/graviz.dart';

abstract class TilePlanUtil {
  static const _epsilon = 1e-9;
  static const int _maxMeasuredElementCount = 4096;
  static const double _largePrimitiveRatio = 0.3;

  TilePlanUtil._();

  /// 计算候选总成本，数值越小越优
  static double candidateCost(
    TileBuildContext input,
    TilePlanStats stats,
    TileCandidate candidate,
    TileMeasure measure,
  ) {
    final tileCount = candidate.colCount * candidate.rowCount;
    final dataLimitRequired = requiresDataLimit(input.markType);
    final overflow = max(0, measure.maxData - dataLimit(input.dataCount));
    // 点状/柱状图元要求严格压住单 Cell 数据量，线面类只作为弱惩罚
    final overLimitPenalty = dataLimitRequired && overflow > 0
        ? 100000 + overflow * 1000 + measure.overLimitCount * 250
        : overflow * 12;
    final duplicatePenalty = max(0.0, measure.duplicationFactor - 1) * (dataLimitRequired ? 80 : 260);
    final visiblePenalty = measure.visibleTileCount * (dataLimitRequired ? 0.8 : 1.5);
    final primitive = _primitivePenalty(input, stats, candidate);
    final ratio = candidate.allowLargeCell ? 0.0 : _ratioPenalty(input, candidate);
    final p95Penalty = dataLimitRequired ? measure.p95Data * 0.25 : measure.p95Data * 0.05;
    final tilePenalty = dataLimitRequired ? tileCount.toDouble() : tileCount * 2.0;

    return overLimitPenalty + duplicatePenalty + visiblePenalty + primitive + ratio + p95Penalty + tilePenalty;
  }

  /// 惩罚图元相对 Cell 过大的候选
  /// 线/面/path 使用更强惩罚，因为跨 Cell 重复录制通常比多画几个点更贵
  static double _primitivePenalty(TileBuildContext input, TilePlanStats stats, TileCandidate candidate) {
    final cols = candidate.colCount;
    final rows = candidate.rowCount;
    final cw = input.contentSize.width / cols;
    final ch = input.contentSize.height / rows;
    final p95 = stats.primitiveStats;
    if (isLineLikeMark(input.markType)) {
      final pressure = max(
        p95.p95Width / max(1.0, cw * _largePrimitiveRatio),
        p95.p95Height / max(1.0, ch * _largePrimitiveRatio),
      );
      return pressure > 1 ? pressure * pressure * 400 : 0;
    }
    final safeEdge = max(8.0, p95.p95Size * 2);
    final pressure = safeEdge / max(1.0, min(cw, ch));
    return pressure > 1 ? pressure * 160 : 0;
  }

  /// 惩罚违反单方向 15% 尺寸占比的候选
  static double _ratioPenalty(TileBuildContext input, TileCandidate candidate) {
    final cols = candidate.colCount;
    final rows = candidate.rowCount;
    final cw = input.contentSize.width / cols;
    final ch = input.contentSize.height / rows;
    final xOverflow = max(0.0, cw / max(1.0, input.contentSize.width) - maxCellContentRatio);
    final yOverflow = max(0.0, ch / max(1.0, input.contentSize.height) - maxCellContentRatio);
    return (xOverflow + yOverflow) * 100000;
  }

  /// 快速测量均匀网格候选
  /// 均匀网格可直接把元素边界映射到行列范围，避免逐 Cell 扫描
  static TileMeasure measureUniformCandidate(
    TileBuildContext input,
    TileCandidate candidate, {
    Int32List? countBuffer,
    Int32List? scratchBuffer,
  }) {
    final cols = candidate.colCount;
    final rows = candidate.rowCount;
    final tileCount = cols * rows;
    final counts = (countBuffer != null && countBuffer.length >= tileCount)
        ? (countBuffer..fillRange(0, tileCount, 0))
        : Int32List(tileCount);
    final width = input.contentSize.width;
    final height = input.contentSize.height;
    final invCw = width > 0 ? cols / width : 0.0;
    final invCh = height > 0 ? rows / height : 0.0;
    final maxCol = cols - 1;
    final maxRow = rows - 1;

    for (final rect in input.elementRects) {
      final c0 = _cellIndexInv(rect.left, invCw, maxCol);
      final c1 = _cellIndexInv(rect.right - _epsilon, invCw, maxCol);
      final r0 = _cellIndexInv(rect.top, invCh, maxRow);
      final r1 = _cellIndexInv(rect.bottom - _epsilon, invCh, maxRow);
      for (var row = r0; row <= r1; row++) {
        final rowOffset = row * cols;
        for (var col = c0; col <= c1; col++) {
          counts[rowOffset + col]++;
        }
      }
    }

    final visible = _visibleUniformCount(input, cols, rows);
    return _measureFromCounts(input, counts, tileCount, visible, scratchBuffer: scratchBuffer);
  }

  /// 从每个 Cell 的原始计数归纳出评分所需指标
  /// 当输入来自采样边界时会按 elementScale 放大；来自 elementStore 时 scale 固定为 1
  static TileMeasure _measureFromCounts(
    TileBuildContext input,
    Int32List rawCounts,
    int tileCount,
    int visibleTileCount, {
    double? scale,
    Int32List? scratchBuffer,
  }) {
    if (tileCount <= 0) {
      return const TileMeasure(
        maxData: 0,
        p95Data: 0,
        overLimitCount: 0,
        nonEmptyCount: 0,
        recordedRefs: 0,
        visibleTileCount: 0,
        duplicationFactor: 0,
      );
    }
    final effectiveScale = scale ?? input.elementScale;
    final scaled = (scratchBuffer != null && scratchBuffer.length >= tileCount)
        ? Int32List.sublistView(scratchBuffer, 0, tileCount)
        : Int32List(tileCount);
    final dataLimitV = dataLimit(input.dataCount);
    var overLimitCount = 0;
    var nonEmptyCount = 0;
    var recordedRefs = 0;
    if (effectiveScale == 1.0) {
      for (var i = 0; i < tileCount; i++) {
        final count = rawCounts[i];
        scaled[i] = count;
        if (count > dataLimitV) overLimitCount++;
        if (count > 0) nonEmptyCount++;
        recordedRefs += count;
      }
    } else {
      for (var i = 0; i < tileCount; i++) {
        final count = (rawCounts[i] * effectiveScale).ceil();
        scaled[i] = count;
        if (count > dataLimitV) overLimitCount++;
        if (count > 0) nonEmptyCount++;
        recordedRefs += count;
      }
    }
    // 排序后直接得到 max 和 p95，后续评分避免被平均值掩盖热点 Cell
    scaled.sort();
    final maxData = scaled[tileCount - 1];
    final p95Data = scaled[(tileCount * 0.95).floor().clamp(0, tileCount - 1)];
    final duplicationFactor = input.dataCount <= 0 ? 0.0 : recordedRefs / input.dataCount;
    return TileMeasure(
      maxData: maxData,
      p95Data: p95Data,
      overLimitCount: overLimitCount,
      nonEmptyCount: nonEmptyCount,
      recordedRefs: recordedRefs,
      visibleTileCount: visibleTileCount,
      duplicationFactor: duplicationFactor,
    );
  }

  /// 候选排序：先按成本，再按瓦片数量，最后按最大 Cell 数据量
  static int compareScoredCandidate(ScoredTileCandidate a, ScoredTileCandidate b) {
    final c = a.cost.compareTo(b.cost);
    if (c != 0) return c;
    final tc = (a.candidate.colCount * a.candidate.rowCount).compareTo(b.candidate.colCount * b.candidate.rowCount);
    if (tc != 0) return tc;
    return a.measure.maxData.compareTo(b.measure.maxData);
  }

  /// 估算均匀网格在当前 viewport 下会命中的 Cell 数量
  static int _visibleUniformCount(TileBuildContext input, int cols, int rows) {
    final viewport = input.viewportRect ?? input.contentRect;
    final clipped = viewport.intersect(input.contentRect);
    if (clipped.isEmpty) return cols * rows;
    final cw = input.contentSize.width / cols;
    final ch = input.contentSize.height / rows;
    final c0 = _cellIndex(clipped.left, cw, cols);
    final c1 = _cellIndex(clipped.right - _epsilon, cw, cols);
    final r0 = _cellIndex(clipped.top, ch, rows);
    final r1 = _cellIndex(clipped.bottom - _epsilon, ch, rows);
    return max(0, c1 - c0 + 1) * max(0, r1 - r0 + 1);
  }

  /// 将像素坐标映射到均匀网格索引，并处理边界裁剪
  static int _cellIndex(double value, double cellSize, int count) {
    if (!value.isFinite || cellSize <= 0) return 0;
    return (value / cellSize).floor().clamp(0, count - 1);
  }

  static int _cellIndexInv(double value, double invCellSize, int maxIndex) {
    if (!value.isFinite || invCellSize <= 0) return 0;
    final idx = (value * invCellSize).floor();
    if (idx <= 0) return 0;
    if (idx >= maxIndex) return maxIndex;
    return idx;
  }

  /// 对指定长度做均匀一维切分
  static List<DoubleRange> uniformPartitions(double length, int count) {
    final safeCount = max(1, count);
    return List.generate(safeCount, (i) => DoubleRange(i * length / safeCount, (i + 1) * length / safeCount));
  }

  /// 两两合并分区，用于超出 512 上限时降低候选数量
  static List<DoubleRange> mergePartitions(List<DoubleRange> partitions) {
    if (partitions.length <= 1) return partitions;
    final result = <DoubleRange>[];
    for (var i = 0; i < partitions.length; i += 2) {
      final end = min(partitions.length - 1, i + 1);
      result.add(DoubleRange(partitions[i].start, partitions[end].end));
    }
    return result;
  }

  /// 收集元素边界样本
  /// 大数据集采用等距采样，避免只截取前 N 条导致时间序列或排序数据偏向开头
  static List<Rect> collectElementRects(Iterable<Element> elements) {
    if (elements is List<Element> && elements.length > _maxMeasuredElementCount) {
      final rects = <Rect>[];
      final step = elements.length / _maxMeasuredElementCount;
      for (var i = 0; i < _maxMeasuredElementCount; i++) {
        final element = elements[(i * step).floor().clamp(0, elements.length - 1)];
        final rect = element.boundary.asRect;
        if (isValidRect(rect)) {
          rects.add(rect);
        }
      }
      return rects;
    }
    final rects = <Rect>[];
    for (final element in elements) {
      final rect = element.boundary.asRect;
      if (isValidRect(rect)) {
        rects.add(rect);
        if (rects.length >= _maxMeasuredElementCount) break;
      }
    }
    return rects;
  }

  /// 读取 scale 的最终 domain，用于调试确认 nice 后范围
  static List<Object> scaleDomain(Scale? scale) {
    if (scale == null) return const [];
    return List<Object>.unmodifiable(scale.domain.nonNulls);
  }

  /// 根据 15% 规则计算单方向最少切分数
  static int minSplitCount(double length, {required bool largePrimitive}) {
    if (largePrimitive) return 1;
    if (!length.isFinite || length <= 0) return 1;
    return max(1, (length / (length * maxCellContentRatio)).ceil());
  }

  static int dataLimit(int dataCount) {
    return min(maxCellDataAbsolute, max(1, (dataCount * 0.1).ceil()));
  }

  /// 判断 mark 是否需要严格执行单 Cell 数据量上限
  static bool requiresDataLimit(MarkType type) => !type.isCompositeElement;

  static bool isLineLikeMark(MarkType type) => type.dimension == 1;

  static bool isUsableSize(Size size) => size.isFinite && !size.isEmpty;

  static bool isValidRect(Rect rect) => !rect.isEmpty && rect.isFinite;
}
