import 'package:flutter/foundation.dart';

enum PerformanceScene {
  spatialCanvas('空间漫游', 'Point / Cell + RTree + 分页 Atlas'),
  realtimeStream('高频流矩阵', 'DataBucket rangePatch 局部刷写'),
  hierarchyTree('万级层级树', 'TreeMark / TreeMap + 世界瓦片 + LOD'),
  networkGraph('大规模图网络', 'GraphMark 静态拖拽 / 力导帧预算'),
  millionSeries('百万时序流', '时序数据生成 + LineMark 降采样');

  final String label;
  final String subtitle;
  const PerformanceScene(this.label, this.subtitle);
}

enum ScaleTier {
  small('常规'),
  medium('中规模'),
  large('大规模'),
  extreme('极限');

  final String label;
  const ScaleTier(this.label);
}

enum SpatialMarkKind {
  point('散点 (Circle)'),
  cell('热力矩阵 (Rect)');

  final String label;
  const SpatialMarkKind(this.label);
}

enum SpatialDistribution {
  clustered('多簇'),
  uniform('均匀');

  final String label;
  const SpatialDistribution(this.label);
}

enum TreeLayoutKind {
  d3Tree('整齐树 (TidyTreeLayout.uniform)'),
  rectTreeMap('矩形树图 (TreeMap)');

  final String label;
  const TreeLayoutKind(this.label);
}

enum GraphLayoutKind {
  staticGrid('静态网格 (拖拽局部更新)'),
  forceDirected('动态力导向 (帧预算迭代)');

  final String label;
  const GraphLayoutKind(this.label);
}

enum StreamUpdateMode {
  rangePatch('局部 rangePatch'),
  fullReplace('全量 setData');

  final String label;
  const StreamUpdateMode(this.label);
}

enum StreamUpdatePattern {
  random('随机区段'),
  sequential('顺序扫描'),
  fixed('固定区段');

  final String label;
  const StreamUpdatePattern(this.label);
}

enum SeriesSampleMode {
  lttb('LTTB'),
  min('Min'),
  max('Max'),
  median('Median'),
  first('First'),
  last('Last'),
  none('关闭采样');

  final String label;
  const SeriesSampleMode(this.label);
}

@immutable
final class PerformancePreset {
  final String id;
  final String title;
  final String tag;
  final PerformanceConfig config;

  const PerformancePreset({
    required this.id,
    required this.title,
    required this.tag,
    required this.config,
  });
}

@immutable
final class PerformanceConfig {
  final PerformanceScene scene;
  final ScaleTier tier;
  final int customItemCount; // 0 使用档位默认值
  final int customGridCols;
  final int customGridRows;

  // 全局渲染与缓存参数
  final bool markTile;
  final int markMaxCacheTiles;
  final bool drawTileArea;
  final int batchColorCount; // 0 使用场景默认色数
  final bool sortByColor;
  final double fillOpacity;
  final double outlineWidth;
  final double lineOpacity;

  final bool showHud;
  final bool collectDrawStats;
  final int targetFrameRate;

  // 标签预算
  final bool enableLabel;
  final int maxVisibleLabels; // 0 表示不限制
  final double minLabelScale;

  // 场景 1：空间散点 / 矩阵
  final SpatialMarkKind spatialMarkKind;
  final double initialZoom;
  final bool enableHoverHighlight;
  final SpatialDistribution spatialDistribution;
  final double spatialPointSize; // 0 使用随数据量调整的默认值

  // 场景 2：高频实时流
  final bool streamRunning;
  final int streamFps;
  final int streamBatchSize; // 0 刷写整张矩阵
  final StreamUpdateMode streamUpdateMode;
  final StreamUpdatePattern streamUpdatePattern;
  final int streamCommitWindowMs;

  // 场景 3：层级树 / Treemap
  final TreeLayoutKind treeLayoutKind;
  final double minSubtreeExtent;
  final int maxVisibleDepth; // 0 表示不限制
  final int treeBranchFactor; // 0 使用随深度变化的默认分支数
  final double treeMapPadding;

  // 场景 4：图网络
  final GraphLayoutKind graphLayoutKind;
  final int graphAvgDegree;
  final int forceFrameBudgetMs;
  final int forceMaxIterations;
  final double forceTheta;
  final bool enableNodeDrag;

  // 场景 5：百万时序
  final SeriesSampleMode seriesSampleMode;
  final int seriesSampleThreshold;
  final bool seriesGenerateInBackground;
  final int seriesVisiblePercent;

  const PerformanceConfig({
    this.scene = PerformanceScene.spatialCanvas,
    this.tier = ScaleTier.large,
    this.customItemCount = 0,
    this.customGridCols = 0,
    this.customGridRows = 0,
    this.markTile = true,
    this.markMaxCacheTiles = 256,
    this.drawTileArea = false,
    this.batchColorCount = 0,
    this.sortByColor = true,
    this.fillOpacity = 1,
    this.outlineWidth = 0,
    this.lineOpacity = 1,
    this.showHud = true,
    this.collectDrawStats = true,
    this.targetFrameRate = 60,
    this.enableLabel = false,
    this.maxVisibleLabels = 80,
    this.minLabelScale = 1.5,
    this.spatialMarkKind = SpatialMarkKind.point,
    this.initialZoom = 4.0,
    this.enableHoverHighlight = true,
    this.spatialDistribution = SpatialDistribution.clustered,
    this.spatialPointSize = 0,
    this.streamRunning = true,
    this.streamFps = 30,
    this.streamBatchSize = 200,
    this.streamUpdateMode = StreamUpdateMode.rangePatch,
    this.streamUpdatePattern = StreamUpdatePattern.random,
    this.streamCommitWindowMs = 0,
    this.treeLayoutKind = TreeLayoutKind.d3Tree,
    this.minSubtreeExtent = 8.0,
    this.maxVisibleDepth = 8,
    this.treeBranchFactor = 0,
    this.treeMapPadding = 1,
    this.graphLayoutKind = GraphLayoutKind.forceDirected,
    this.graphAvgDegree = 3,
    this.forceFrameBudgetMs = 12,
    this.forceMaxIterations = 400,
    this.forceTheta = 0.85,
    this.enableNodeDrag = true,
    this.seriesSampleMode = SeriesSampleMode.lttb,
    this.seriesSampleThreshold = 2000,
    this.seriesGenerateInBackground = true,
    this.seriesVisiblePercent = 100,
  });

  static const int minItemCount = 2;
  static const int minGridDimension = 2;
  static const int _maxSpatialPoints = 400000;
  static const int _maxSpatialGridDimension = 600;
  static const int _maxStreamGridDimension = 250;
  static const int _maxTreeNodes = 80000;
  static const int _maxForceNodes = 8000;
  static const int _maxStaticGraphNodes = 30000;
  static const int _maxSeriesPoints = 2000000;

  bool get usesGrid =>
      scene == PerformanceScene.realtimeStream ||
      (scene == PerformanceScene.spatialCanvas &&
          spatialMarkKind == SpatialMarkKind.cell);

  int get batchColorLimit => switch (scene) {
    PerformanceScene.hierarchyTree || PerformanceScene.networkGraph => 8,
    _ => 32,
  };

  int get effectiveBatchColorCount => batchColorCount <= 0
      ? (usesGrid ? 10 : 8)
      : batchColorCount.clamp(1, batchColorLimit);

  bool get supportsLineOpacity => switch (scene) {
    PerformanceScene.networkGraph || PerformanceScene.millionSeries => true,
    PerformanceScene.hierarchyTree => treeLayoutKind == TreeLayoutKind.d3Tree,
    _ => false,
  };

  int get itemCountLimit => switch (scene) {
    PerformanceScene.spatialCanvas => _maxSpatialPoints,
    PerformanceScene.realtimeStream =>
      _maxStreamGridDimension * _maxStreamGridDimension,
    PerformanceScene.hierarchyTree => _maxTreeNodes,
    PerformanceScene.networkGraph => _graphNodeLimit,
    PerformanceScene.millionSeries => _maxSeriesPoints,
  };

  int get gridDimensionLimit => scene == PerformanceScene.realtimeStream
      ? _maxStreamGridDimension
      : _maxSpatialGridDimension;

  int get _graphNodeLimit => graphLayoutKind == GraphLayoutKind.forceDirected
      ? _maxForceNodes
      : _maxStaticGraphNodes;

  int get tierItemCount => switch (scene) {
    PerformanceScene.spatialCanvas => _tierSpatialPointCount,
    PerformanceScene.realtimeStream =>
      _tierStreamGridDims.$1 * _tierStreamGridDims.$2,
    PerformanceScene.hierarchyTree => _tierTreeNodeCount,
    PerformanceScene.networkGraph => _tierGraphNodeCount,
    PerformanceScene.millionSeries => _tierSeriesPointCount,
  };

  (int, int) get tierGridDims => scene == PerformanceScene.realtimeStream
      ? _tierStreamGridDims
      : _tierSpatialGridDims;

  int get spatialPointCount =>
      _resolveCount(_tierSpatialPointCount, _maxSpatialPoints);
  (int, int) get spatialGridDims =>
      _resolveGrid(_tierSpatialGridDims, _maxSpatialGridDimension);
  (int, int) get streamGridDims =>
      _resolveGrid(_tierStreamGridDims, _maxStreamGridDimension);
  int get treeNodeCount => _resolveCount(_tierTreeNodeCount, _maxTreeNodes);
  int get graphNodeCount => _resolveCount(_tierGraphNodeCount, _graphNodeLimit);
  int get seriesPointCount =>
      _resolveCount(_tierSeriesPointCount, _maxSeriesPoints);

  int get effectiveStreamBatchSize {
    final (cols, rows) = streamGridDims;
    final size = cols * rows;
    return streamBatchSize == 0 ? size : streamBatchSize.clamp(1, size);
  }

  int _resolveCount(int defaultCount, int limit) => customItemCount == 0
      ? defaultCount
      : customItemCount.clamp(minItemCount, limit);

  (int, int) _resolveGrid((int, int) defaults, int limit) => (
    customGridCols == 0
        ? defaults.$1
        : customGridCols.clamp(minGridDimension, limit),
    customGridRows == 0
        ? defaults.$2
        : customGridRows.clamp(minGridDimension, limit),
  );

  int get _tierSpatialPointCount => switch (tier) {
    ScaleTier.small => 10000,
    ScaleTier.medium => 50000,
    ScaleTier.large => 100000,
    ScaleTier.extreme => 200000,
  };

  (int, int) get _tierSpatialGridDims => switch (tier) {
    ScaleTier.small => (100, 100),
    ScaleTier.medium => (250, 200),
    ScaleTier.large => (400, 250),
    ScaleTier.extreme => (500, 400),
  };

  (int, int) get _tierStreamGridDims => switch (tier) {
    ScaleTier.small => (50, 50),
    ScaleTier.medium => (80, 80),
    ScaleTier.large => (100, 100),
    ScaleTier.extreme => (150, 150),
  };

  int get _tierTreeNodeCount => switch (tier) {
    ScaleTier.small => 2000,
    ScaleTier.medium => 8000,
    ScaleTier.large => 20000,
    ScaleTier.extreme => 50000,
  };

  int get _tierGraphNodeCount {
    if (graphLayoutKind == GraphLayoutKind.forceDirected) {
      return switch (tier) {
        ScaleTier.small => 400,
        ScaleTier.medium => 1200,
        ScaleTier.large => 2500,
        ScaleTier.extreme => 5000,
      };
    }
    return switch (tier) {
      ScaleTier.small => 1000,
      ScaleTier.medium => 4000,
      ScaleTier.large => 10000,
      ScaleTier.extreme => 20000,
    };
  }

  int get _tierSeriesPointCount => switch (tier) {
    ScaleTier.small => 50000,
    ScaleTier.medium => 200000,
    ScaleTier.large => 500000,
    ScaleTier.extreme => 1000000,
  };

  String get currentScaleSummary => switch (scene) {
    PerformanceScene.spatialCanvas =>
      spatialMarkKind == SpatialMarkKind.point
          ? '${_fmt(spatialPointCount)} 点'
          : '${spatialGridDims.$1}×${spatialGridDims.$2} (${_fmt(spatialGridDims.$1 * spatialGridDims.$2)} 格)',
    PerformanceScene.realtimeStream =>
      '${streamGridDims.$1}×${streamGridDims.$2} (${_fmt(streamGridDims.$1 * streamGridDims.$2)} 格)',
    PerformanceScene.hierarchyTree => '${_fmt(treeNodeCount)} 节点',
    PerformanceScene.networkGraph => '${_fmt(graphNodeCount)} 节点',
    PerformanceScene.millionSeries => '${_fmt(seriesPointCount)} 时序点',
  };

  /// 只在当前场景的构图参数变化时重建，推流和 HUD 参数可热切换。
  bool needsChartRebuild(PerformanceConfig other) {
    if (scene != other.scene ||
        markTile != other.markTile ||
        (markTile && markMaxCacheTiles != other.markMaxCacheTiles) ||
        drawTileArea != other.drawTileArea ||
        collectDrawStats != other.collectDrawStats ||
        (scene != PerformanceScene.millionSeries &&
            (effectiveBatchColorCount != other.effectiveBatchColorCount ||
                fillOpacity != other.fillOpacity ||
                outlineWidth != other.outlineWidth)) ||
        (scene == PerformanceScene.spatialCanvas &&
            sortByColor != other.sortByColor) ||
        (supportsLineOpacity && lineOpacity != other.lineOpacity)) {
      return true;
    }
    if (supportsLabels &&
        (enableLabel != other.enableLabel ||
            (enableLabel &&
                (maxVisibleLabels != other.maxVisibleLabels ||
                    minLabelScale != other.minLabelScale)))) {
      return true;
    }
    return switch (scene) {
      PerformanceScene.spatialCanvas =>
        spatialMarkKind != other.spatialMarkKind ||
            initialZoom != other.initialZoom ||
            enableHoverHighlight != other.enableHoverHighlight ||
            (spatialMarkKind == SpatialMarkKind.point
                ? spatialPointCount != other.spatialPointCount ||
                      spatialDistribution != other.spatialDistribution ||
                      spatialPointSize != other.spatialPointSize
                : spatialGridDims != other.spatialGridDims),
      PerformanceScene.realtimeStream =>
        streamGridDims != other.streamGridDims ||
            streamCommitWindowMs != other.streamCommitWindowMs,
      PerformanceScene.hierarchyTree =>
        treeNodeCount != other.treeNodeCount ||
            treeLayoutKind != other.treeLayoutKind ||
            treeBranchFactor != other.treeBranchFactor ||
            maxVisibleDepth != other.maxVisibleDepth ||
            (treeLayoutKind == TreeLayoutKind.d3Tree
                ? minSubtreeExtent != other.minSubtreeExtent
                : treeMapPadding != other.treeMapPadding),
      PerformanceScene.networkGraph =>
        graphNodeCount != other.graphNodeCount ||
            graphLayoutKind != other.graphLayoutKind ||
            graphAvgDegree != other.graphAvgDegree ||
            enableNodeDrag != other.enableNodeDrag ||
            (graphLayoutKind == GraphLayoutKind.forceDirected &&
                (forceFrameBudgetMs != other.forceFrameBudgetMs ||
                    forceMaxIterations != other.forceMaxIterations ||
                    forceTheta != other.forceTheta)),
      PerformanceScene.millionSeries =>
        seriesPointCount != other.seriesPointCount ||
            seriesGenerateInBackground != other.seriesGenerateInBackground ||
            seriesVisiblePercent != other.seriesVisiblePercent ||
            seriesSampleMode != other.seriesSampleMode ||
            (seriesSampleMode != SeriesSampleMode.none &&
                seriesSampleThreshold != other.seriesSampleThreshold),
    };
  }

  bool get supportsLabels => switch (scene) {
    PerformanceScene.spatialCanvas ||
    PerformanceScene.hierarchyTree ||
    PerformanceScene.networkGraph => true,
    _ => false,
  };

  PerformanceConfig copyWith({
    PerformanceScene? scene,
    ScaleTier? tier,
    int? customItemCount,
    int? customGridCols,
    int? customGridRows,
    bool? markTile,
    int? markMaxCacheTiles,
    bool? drawTileArea,
    bool? printDrawInfo,
    int? batchColorCount,
    bool? sortByColor,
    double? fillOpacity,
    double? outlineWidth,
    double? lineOpacity,
    bool? showHud,
    bool? collectDrawStats,
    int? targetFrameRate,
    bool? enableLabel,
    int? maxVisibleLabels,
    double? minLabelScale,
    SpatialMarkKind? spatialMarkKind,
    double? initialZoom,
    bool? enableHoverHighlight,
    SpatialDistribution? spatialDistribution,
    double? spatialPointSize,
    bool? streamRunning,
    int? streamFps,
    int? streamBatchSize,
    StreamUpdateMode? streamUpdateMode,
    StreamUpdatePattern? streamUpdatePattern,
    int? streamCommitWindowMs,
    TreeLayoutKind? treeLayoutKind,
    double? minSubtreeExtent,
    int? maxVisibleDepth,
    int? treeBranchFactor,
    double? treeMapPadding,
    GraphLayoutKind? graphLayoutKind,
    int? graphAvgDegree,
    int? forceFrameBudgetMs,
    int? forceMaxIterations,
    double? forceTheta,
    bool? enableNodeDrag,
    SeriesSampleMode? seriesSampleMode,
    int? seriesSampleThreshold,
    bool? seriesGenerateInBackground,
    int? seriesVisiblePercent,
  }) {
    return PerformanceConfig(
      scene: scene ?? this.scene,
      tier: tier ?? this.tier,
      customItemCount: customItemCount ?? this.customItemCount,
      customGridCols: customGridCols ?? this.customGridCols,
      customGridRows: customGridRows ?? this.customGridRows,
      markTile: markTile ?? this.markTile,
      markMaxCacheTiles: markMaxCacheTiles ?? this.markMaxCacheTiles,
      drawTileArea: drawTileArea ?? this.drawTileArea,
      batchColorCount: batchColorCount ?? this.batchColorCount,
      sortByColor: sortByColor ?? this.sortByColor,
      fillOpacity: fillOpacity ?? this.fillOpacity,
      outlineWidth: outlineWidth ?? this.outlineWidth,
      lineOpacity: lineOpacity ?? this.lineOpacity,
      showHud: showHud ?? this.showHud,
      collectDrawStats: collectDrawStats ?? this.collectDrawStats,
      targetFrameRate: targetFrameRate ?? this.targetFrameRate,
      enableLabel: enableLabel ?? this.enableLabel,
      maxVisibleLabels: maxVisibleLabels ?? this.maxVisibleLabels,
      minLabelScale: minLabelScale ?? this.minLabelScale,
      spatialMarkKind: spatialMarkKind ?? this.spatialMarkKind,
      initialZoom: initialZoom ?? this.initialZoom,
      enableHoverHighlight: enableHoverHighlight ?? this.enableHoverHighlight,
      spatialDistribution: spatialDistribution ?? this.spatialDistribution,
      spatialPointSize: spatialPointSize ?? this.spatialPointSize,
      streamRunning: streamRunning ?? this.streamRunning,
      streamFps: streamFps ?? this.streamFps,
      streamBatchSize: streamBatchSize ?? this.streamBatchSize,
      streamUpdateMode: streamUpdateMode ?? this.streamUpdateMode,
      streamUpdatePattern: streamUpdatePattern ?? this.streamUpdatePattern,
      streamCommitWindowMs: streamCommitWindowMs ?? this.streamCommitWindowMs,
      treeLayoutKind: treeLayoutKind ?? this.treeLayoutKind,
      minSubtreeExtent: minSubtreeExtent ?? this.minSubtreeExtent,
      maxVisibleDepth: maxVisibleDepth ?? this.maxVisibleDepth,
      treeBranchFactor: treeBranchFactor ?? this.treeBranchFactor,
      treeMapPadding: treeMapPadding ?? this.treeMapPadding,
      graphLayoutKind: graphLayoutKind ?? this.graphLayoutKind,
      graphAvgDegree: graphAvgDegree ?? this.graphAvgDegree,
      forceFrameBudgetMs: forceFrameBudgetMs ?? this.forceFrameBudgetMs,
      forceMaxIterations: forceMaxIterations ?? this.forceMaxIterations,
      forceTheta: forceTheta ?? this.forceTheta,
      enableNodeDrag: enableNodeDrag ?? this.enableNodeDrag,
      seriesSampleMode: seriesSampleMode ?? this.seriesSampleMode,
      seriesSampleThreshold:
          seriesSampleThreshold ?? this.seriesSampleThreshold,
      seriesGenerateInBackground:
          seriesGenerateInBackground ?? this.seriesGenerateInBackground,
      seriesVisiblePercent: seriesVisiblePercent ?? this.seriesVisiblePercent,
    );
  }

  static String _fmt(int n) {
    if (n % 10000 == 0) return '${n ~/ 10000}万';
    return '$n';
  }
}

const List<PerformancePreset> performancePresets = [
  PerformancePreset(
    id: 'spatial_100k',
    title: '10万点丝滑漫游',
    tag: 'Atlas+合批',
    config: PerformanceConfig(
      scene: PerformanceScene.spatialCanvas,
      tier: ScaleTier.large,
      spatialMarkKind: SpatialMarkKind.point,
      initialZoom: 5.0,
      markTile: true,
      enableLabel: true,
      maxVisibleLabels: 60,
      minLabelScale: 2.5,
    ),
  ),
  PerformancePreset(
    id: 'tile_inspect',
    title: '瓦片与局部脏区透视',
    tag: 'Tile Debug',
    config: PerformanceConfig(
      scene: PerformanceScene.spatialCanvas,
      tier: ScaleTier.medium,
      spatialMarkKind: SpatialMarkKind.cell,
      initialZoom: 4.0,
      markTile: true,
      drawTileArea: true,
      enableHoverHighlight: true,
    ),
  ),
  PerformancePreset(
    id: 'stream_30hz',
    title: '万格高频局部流',
    tag: 'rangePatch',
    config: PerformanceConfig(
      scene: PerformanceScene.realtimeStream,
      tier: ScaleTier.large,
      markTile: true,
      streamRunning: true,
      streamFps: 30,
      streamBatchSize: 200,
      streamUpdateMode: StreamUpdateMode.rangePatch,
    ),
  ),
  PerformancePreset(
    id: 'tree_lod',
    title: '2万节点大树 LOD',
    tag: 'WorldTile+LOD',
    config: PerformanceConfig(
      scene: PerformanceScene.hierarchyTree,
      tier: ScaleTier.large,
      treeLayoutKind: TreeLayoutKind.d3Tree,
      markTile: true,
      minSubtreeExtent: 8.0,
      maxVisibleDepth: 8,
      enableLabel: true,
      maxVisibleLabels: 120,
      minLabelScale: 0.6,
    ),
  ),
  PerformancePreset(
    id: 'graph_force',
    title: '力导向帧预算 + 拖拽',
    tag: 'Iterative+HashGrid',
    config: PerformanceConfig(
      scene: PerformanceScene.networkGraph,
      tier: ScaleTier.medium,
      graphLayoutKind: GraphLayoutKind.forceDirected,
      graphAvgDegree: 3,
      forceFrameBudgetMs: 12,
      enableNodeDrag: true,
    ),
  ),
  PerformancePreset(
    id: 'million_lttb',
    title: '百万时序 LTTB',
    tag: 'Isolate+LTTB',
    config: PerformanceConfig(
      scene: PerformanceScene.millionSeries,
      tier: ScaleTier.extreme,
      seriesSampleMode: SeriesSampleMode.lttb,
      seriesSampleThreshold: 2000,
      markTile: false,
    ),
  ),
];
