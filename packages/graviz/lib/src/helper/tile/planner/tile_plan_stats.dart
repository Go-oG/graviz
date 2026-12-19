import 'dart:math';
import 'dart:ui';

import 'package:graviz/graviz.dart';

const int _distributionGridSize = 16;

/// Tile 规划的统计快照，便于调试和后续策略扩展
final class TilePlanStats {
  final Rect? _dataBounds;
  final List<Object>? _xScaleDomain;
  final List<Object>? _yScaleDomain;
  final PrimitiveStats primitiveStats;
  final TileDistribution? _distributionStats;
  final TileBuildContext? _context;

  late final Rect dataBounds = _dataBounds ?? (BoundsUtil.rectsBounds(_context?.elementRects ?? const []) ?? Rect.zero);
  late final List<Object> xScaleDomain = _xScaleDomain ?? (_context?.xScaleDomain ?? const []);
  late final List<Object> yScaleDomain = _yScaleDomain ?? (_context?.yScaleDomain ?? const []);
  late final TileDistribution distributionStats =
      _distributionStats ??
      _distributionStatsOf(_context?.elementRects ?? const [], _context?.contentSize ?? Size.zero, dataBounds);

  TilePlanStats({
    required Rect dataBounds,
    required List<Object> xScaleDomain,
    required List<Object> yScaleDomain,
    required this.primitiveStats,
    required TileDistribution distributionStats,
  }) : _dataBounds = dataBounds,
       _xScaleDomain = xScaleDomain,
       _yScaleDomain = yScaleDomain,
       _distributionStats = distributionStats,
       _context = null;

  TilePlanStats._lazy({required this.primitiveStats, required TileBuildContext context})
    : _dataBounds = null,
      _xScaleDomain = null,
      _yScaleDomain = null,
      _distributionStats = null,
      _context = context;

  factory TilePlanStats.of(TileBuildContext context) {
    return TilePlanStats._lazy(primitiveStats: _primitiveStats(context.elementRects), context: context);
  }
}

/// 统计图元边界尺寸的中位数、P95 和最大值
///
/// P95 比 max 更适合作为切分安全依据，避免单个异常大图元支配全部网格
PrimitiveStats _primitiveStats(List<Rect> rects) {
  if (rects.isEmpty) return PrimitiveStats.empty;
  final widths = List<double>.filled(rects.length, 0);
  final heights = List<double>.filled(rects.length, 0);
  for (var i = 0; i < rects.length; i++) {
    final rect = rects[i];
    widths[i] = rect.width.abs();
    heights[i] = rect.height.abs();
  }
  widths.sort();
  heights.sort();
  return PrimitiveStats(
    p50Width: _percentile(widths, 0.50),
    p50Height: _percentile(heights, 0.50),
    p95Width: _percentile(widths, 0.95),
    p95Height: _percentile(heights, 0.95),
    maxWidth: widths.last,
    maxHeight: heights.last,
  );
}

/// 根据元素中心点估算分布形态
///
/// 这里用于指导候选评分和调试，不直接决定最终结果；最终仍以 Cell 相交密度为准
TileDistribution _distributionStatsOf(List<Rect> rects, Size contentSize, Rect bounds) {
  if (rects.isEmpty || !TilePlanUtil.isUsableSize(contentSize)) {
    return const TileDistribution(
      xSpan: 0,
      ySpan: 0,
      contentCoverageRatio: 0,
      densitySkew: 0,
      clusterRatio: 0,
      emptyBucketRatio: 1,
      aspectShape: DistributionShape.sparse,
    );
  }

  final buckets = List<int>.filled(_distributionGridSize * _distributionGridSize, 0);
  final cw = contentSize.width / _distributionGridSize;
  final ch = contentSize.height / _distributionGridSize;
  for (final rect in rects) {
    final center = rect.center;
    final col = (center.dx / cw).floor().clamp(0, _distributionGridSize - 1);
    final row = (center.dy / ch).floor().clamp(0, _distributionGridSize - 1);
    buckets[row * _distributionGridSize + col]++;
  }

  var nonEmptyCount = 0;
  var sumSq = 0.0;
  for (final count in buckets) {
    if (count > 0) nonEmptyCount++;
    sumSq += count * count;
  }
  final bucketCount = buckets.length;
  final mean = rects.length / bucketCount;

  final variance = sumSq / bucketCount - mean * mean;
  final densitySkew = mean > 0 ? sqrt(max(0.0, variance)) / mean : 0.0;

  final sorted = buckets.toList()..sort((a, b) => b.compareTo(a));
  final topCount = max(1, (bucketCount * 0.25).ceil());
  final topSum = sorted.take(topCount).fold<int>(0, (sum, value) => sum + value);
  final clusterRatio = rects.isEmpty ? 0.0 : topSum / rects.length;
  final emptyBucketRatio = 1 - nonEmptyCount / bucketCount;
  final xSpan = bounds.width;
  final ySpan = bounds.height;
  final contentArea = max(1.0, contentSize.width * contentSize.height);
  final contentCoverageRatio = (bounds.width * bounds.height / contentArea).clamp(0.0, 1.0).toDouble();

  final shape = switch ((emptyBucketRatio, clusterRatio, densitySkew, xSpan, ySpan)) {
    (> 0.65, _, _, _, _) => DistributionShape.sparse,
    (_, > 0.65, > 2.5, _, _) => DistributionShape.clustered,
    (_, _, _, final x, final y) when x > y * 3 => DistributionShape.horizontal,
    (_, _, _, final x, final y) when y > x * 3 => DistributionShape.vertical,
    _ => DistributionShape.uniform2D,
  };

  return TileDistribution(
    xSpan: xSpan,
    ySpan: ySpan,
    contentCoverageRatio: contentCoverageRatio,
    densitySkew: densitySkew,
    clusterRatio: clusterRatio,
    emptyBucketRatio: emptyBucketRatio,
    aspectShape: shape,
  );
}

/// 从已排序数组中取近似分位数
double _percentile(List<double> sorted, double p) {
  if (sorted.isEmpty) return 0;
  final index = ((sorted.length - 1) * p).round().clamp(0, sorted.length - 1);
  return sorted[index];
}
