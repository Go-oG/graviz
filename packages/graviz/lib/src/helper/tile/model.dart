import 'dart:math';

/// 元素中心点在内容区内的大致分布形态
enum DistributionShape { uniform2D, horizontal, vertical, clustered, sparse }

/// 用于判断是否需要沿某个方向增加切分的分布统计
final class TileDistribution {
  final double xSpan;
  final double ySpan;
  final double contentCoverageRatio;
  final double densitySkew;
  final double clusterRatio;
  final double emptyBucketRatio;
  final DistributionShape aspectShape;

  const TileDistribution({
    required this.xSpan,
    required this.ySpan,
    required this.contentCoverageRatio,
    required this.densitySkew,
    required this.clusterRatio,
    required this.emptyBucketRatio,
    required this.aspectShape,
  });
}

/// 图元边界尺寸统计，用于避免 Cell 小于图元导致重复录制过多
final class PrimitiveStats {
  final double p50Width;
  final double p50Height;
  final double p95Width;
  final double p95Height;
  final double maxWidth;
  final double maxHeight;

  const PrimitiveStats({
    required this.p50Width,
    required this.p50Height,
    required this.p95Width,
    required this.p95Height,
    required this.maxWidth,
    required this.maxHeight,
  });

  static const empty = PrimitiveStats(p50Width: 0, p50Height: 0, p95Width: 0, p95Height: 0, maxWidth: 0, maxHeight: 0);

  double get p95Size => max(p95Width, p95Height);
}

/// 候选 Cell 集合的密度和绘制成本测量结果
final class TileMeasure {
  final int maxData;
  final int p95Data;
  final int overLimitCount;
  final int nonEmptyCount;
  final int recordedRefs;
  final int visibleTileCount;
  final double duplicationFactor;

  const TileMeasure({
    required this.maxData,
    required this.p95Data,
    required this.overLimitCount,
    required this.nonEmptyCount,
    required this.recordedRefs,
    required this.visibleTileCount,
    required this.duplicationFactor,
  });
}

/// 评分后的候选，排序时只比较 cost
final class ScoredTileCandidate {
  final TileCandidate candidate;
  final TileMeasure measure;
  final double cost;

  const ScoredTileCandidate({required this.candidate, required this.measure, required this.cost});
}

/// 一个可参与评分的 Tile 候选
final class TileCandidate {
  final int colCount;
  final int rowCount;
  final int cellWidth;
  final int cellHeight;
  final String reason;
  final bool allowLargeCell;

  const TileCandidate({
    required this.colCount,
    required this.rowCount,
    required this.cellWidth,
    required this.cellHeight,
    required this.reason,
    this.allowLargeCell = false,
  });
}
