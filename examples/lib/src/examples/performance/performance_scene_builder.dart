import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';
import 'package:graviz_tree/graviz_tree.dart';

import 'performance_config.dart';
import 'performance_data.dart';

final class BuiltPerformanceScene {
  final ChartOption option;
  final List<Disposable> disposables;
  final ConstDataProvider<GridCellDatum>? streamProvider;
  final int streamCols;
  final int streamRows;
  final int logicalItemCount;
  final double dataBuildMs;
  final String pipelineSummary;

  const BuiltPerformanceScene({
    required this.option,
    required this.disposables,
    required this.logicalItemCount,
    required this.dataBuildMs,
    required this.pipelineSummary,
    this.streamProvider,
    this.streamCols = 0,
    this.streamRows = 0,
  });

  void disposeResources() {
    for (final item in disposables) {
      item.dispose();
    }
  }
}

Future<BuiltPerformanceScene> buildPerformanceScene(
  PerformanceConfig config, {
  required DrawStatsCallback onDrawStats,
}) async {
  return switch (config.scene) {
    PerformanceScene.spatialCanvas => _buildSpatialCanvas(config, onDrawStats),
    PerformanceScene.realtimeStream => _buildRealtimeStream(
      config,
      onDrawStats,
    ),
    PerformanceScene.hierarchyTree => _buildHierarchyTree(config, onDrawStats),
    PerformanceScene.networkGraph => _buildNetworkGraph(config, onDrawStats),
    PerformanceScene.millionSeries => await _buildMillionSeries(
      config,
      onDrawStats,
    ),
  };
}

EngineConfig _advanceConfig(
  PerformanceConfig config,
  DrawStatsCallback onDrawStats,
) {
  return EngineConfig(
    enableMarkTiling: config.markTile,
    maxCacheMarkTiles: config.markMaxCacheTiles,
    debugShowTileBounds: config.drawTileArea,
    onDrawStats: config.collectDrawStats ? onDrawStats : null,
  );
}

List<PaintStyle> _fillStyles(PerformanceConfig config, List<Color> palette) {
  final count = config.effectiveBatchColorCount;
  final opacity = config.fillOpacity.clamp(0.0, 1.0);
  final stroke = config.outlineWidth > 0 ? const Color(0xCCFFFFFF) : null;
  return List.generate(count, (i) {
    final position = i * (palette.length - 1) / math.max(1, count - 1);
    final index = position.floor();
    final color = count <= palette.length
        ? palette[i]
        : Color.lerp(
            palette[index],
            palette[math.min(index + 1, palette.length - 1)],
            position - index,
          )!;
    return PaintStyle(
      fillColor: color.withValues(alpha: opacity),
      strokeColor: stroke,
      strokeWidth: config.outlineWidth,
    );
  }, growable: false);
}

DataLabel? _buildBudgetLabel(
  PerformanceConfig config,
  String? Function(MarkElement element) textGetter,
) {
  if (!config.enableLabel) return null;
  return DataLabel(
    text: (element) {
      final text = textGetter(element);
      if (text == null || text.isEmpty) return null;
      return LabelData([LabelItem(text)]);
    },
    maxVisibleCount: config.maxVisibleLabels > 0
        ? config.maxVisibleLabels
        : null,
    minVisibleScale: config.minLabelScale,
    style: (_) => const LabelStyle(
      textStyle: TextStyle(
        color: Color(0xFF1F2937),
        fontSize: 10,
        fontFamily: 'NotoSansSC',
      ),
      maxLines: 1,
    ),
  );
}

/// 去掉默认注入的 MarkTransform，配合显式 Band Scale，精准命中 DataManager.rangePatch 快路径
final class _RangePatchCellMark extends CellMark<GridCellDatum> {
  _RangePatchCellMark({
    required super.encoders,
    required super.dataProvider,
    super.animation,
    super.tileCache,
    super.label,
    super.id,
  });

  @override
  List<MarkTransform> preInferenceTransform() => const [];

  @override
  List<MarkTransform> postInferenceTransform() => const [];
}

BuiltPerformanceScene _buildSpatialCanvas(
  PerformanceConfig config,
  DrawStatsCallback onDrawStats,
) {
  final sw = Stopwatch()..start();
  final zoom = config.initialZoom.clamp(1.0, 20.0);
  final sliders = <SliderSpec>[];
  if (zoom > 1.0) {
    final pageRatio = (1.0 / (zoom * 2.5)).clamp(0.02, 0.5);
    final span = (1.0 / zoom).clamp(pageRatio, 1.0);
    final start = (0.5 - span * 0.5).clamp(0.0, 1.0 - span);
    final initRange = [start, start + span];
    sliders.add(SliderSpec.x(pageRatio: pageRatio, initValue: initRange));
    sliders.add(SliderSpec.y(pageRatio: pageRatio, initValue: initRange));
  }

  final interactions = <Interaction>[
    CoordPanInteraction(
      enableXDrag: true,
      enableYDrag: true,
      xFling: true,
      yFling: true,
    ),
    CoordZoomInteraction(enableX: true, enableY: true, allowLessOne: true),
    SliderWheel(),
    if (config.enableHoverHighlight) ElementHighlight(),
    if (config.enableHoverHighlight) TooltipInteraction(),
  ];

  final coord = Cartesian(
    sliders: sliders,
    flingBehavior: FlingBehavior.fling,
    padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
    axisStyles: const [
      AxisSpec.ofX(enable: false),
      AxisSpec.ofY(enable: false),
    ],
  );

  if (config.spatialMarkKind == SpatialMarkKind.point) {
    final data = generateSpatialPoints(
      config.spatialPointCount,
      sortByColor: config.sortByColor,
      colorCount: config.effectiveBatchColorCount,
      uniform: config.spatialDistribution == SpatialDistribution.uniform,
    );
    final styles = _fillStyles(config, perfSolidPalette);
    final provider = ConstDataProvider<SpatialDatum>(
      data,
      idGetter: (d) => d.idKey,
    );
    final dotSize = config.spatialPointSize > 0
        ? config.spatialPointSize
        : config.spatialPointCount >= 100000
        ? 3.2
        : 4.2;
    final mark = PointMark<SpatialDatum>(
      id: 'perf_spatial_point',
      dataProvider: provider,
      animation: AnimationSpec.none,
      tileCache: config.markTile,
      label: _buildBudgetLabel(config, (e) {
        if (e is! LeafElement) return null;
        final origin = e.datum.origin;
        return origin is SpatialDatum ? '#${origin.id}' : null;
      }),
      encoders: [
        Encoder.of(
          dim: Dim.x,
          fieldName: 'x',
          accessor: (d, _) => d.x,
          scale: const ScaleSpec(type: ScaleType.linear, domains: [0, 100]),
        ),
        Encoder.of(
          dim: Dim.y,
          fieldName: 'y',
          accessor: (d, _) => d.y,
          scale: const ScaleSpec(type: ScaleType.linear, domains: [0, 100]),
        ),
        Encoder.of(
          dim: Dim.style,
          fieldName: 'style',
          accessor: (d, _) => styles[d.colorIdx],
        ),
        Encoder.valueOf(dim: Dim.width, value: dotSize),
        Encoder.valueOf(dim: Dim.height, value: dotSize),
      ],
    );
    sw.stop();
    final option = ChartOption(
      marks: [mark],
      coord: [coord],
      legend: const Legend(show: false),
      toolTip: config.enableHoverHighlight
          ? const Tooltip(confine: true)
          : null,
      animation: AnimationSpec.none,
      interactions: interactions,
      advanceConfig: _advanceConfig(config, onDrawStats),
    );
    return BuiltPerformanceScene(
      option: option,
      disposables: [provider],
      logicalItemCount: data.length,
      dataBuildMs: sw.elapsedMicroseconds / 1000.0,
      pipelineSummary:
          'PointMark + RTree + ${config.markTile ? '分页瓦片' : '直接绘制'}',
    );
  }

  final (cols, rows) = config.spatialGridDims;
  final data = generateGridCells(
    cols,
    rows,
    sortByColor: config.sortByColor,
    colorCount: config.effectiveBatchColorCount,
  );
  final styles = _fillStyles(config, perfHeatPalette);
  final provider = ConstDataProvider<GridCellDatum>(
    data,
    idGetter: (d) => d.idKey,
  );
  final xDomains = List<int>.generate(cols, (i) => i, growable: false);
  final yDomains = List<int>.generate(rows, (i) => i, growable: false);

  final mark = _RangePatchCellMark(
    id: 'perf_spatial_cell',
    dataProvider: provider,
    animation: AnimationSpec.none,
    tileCache: config.markTile,
    label: _buildBudgetLabel(config, (e) {
      if (e is! LeafElement) return null;
      final origin = e.datum.origin;
      return origin is GridCellDatum ? origin.value.toStringAsFixed(0) : null;
    }),
    encoders: [
      Encoder.of(
        dim: Dim.x,
        fieldName: 'col',
        accessor: (d, _) => d.col,
        scale: ScaleSpec(
          type: ScaleType.band,
          domains: xDomains,
          innerPadding: 0,
          outerPadding: 0,
        ),
      ),
      Encoder.of(
        dim: Dim.y,
        fieldName: 'row',
        accessor: (d, _) => d.row,
        scale: ScaleSpec(
          type: ScaleType.band,
          domains: yDomains,
          innerPadding: 0,
          outerPadding: 0,
        ),
      ),
      Encoder.of(
        dim: Dim.style,
        fieldName: 'style',
        accessor: (d, _) => styles[d.colorIdx],
      ),
    ],
  );
  sw.stop();

  final option = ChartOption(
    marks: [mark],
    coord: [coord],
    legend: const Legend(show: false),
    toolTip: config.enableHoverHighlight ? const Tooltip(confine: true) : null,
    animation: AnimationSpec.none,
    interactions: interactions,
    advanceConfig: _advanceConfig(config, onDrawStats),
  );
  return BuiltPerformanceScene(
    option: option,
    disposables: [provider],
    logicalItemCount: data.length,
    dataBuildMs: sw.elapsedMicroseconds / 1000.0,
    pipelineSummary:
        'CellMark(Rect) + RTree + ${config.markTile ? '分页瓦片' : '直接绘制'}',
  );
}

BuiltPerformanceScene _buildRealtimeStream(
  PerformanceConfig config,
  DrawStatsCallback onDrawStats,
) {
  final sw = Stopwatch()..start();
  final (cols, rows) = config.streamGridDims;
  final styles = _fillStyles(config, perfHeatPalette);
  // 保持稳定的行列顺序，确保 replaceRange 索引与现有 LeafElement 一一对应
  final data = generateGridCells(
    cols,
    rows,
    sortByColor: false,
    colorCount: config.effectiveBatchColorCount,
  );
  final provider = ConstDataProvider<GridCellDatum>(
    data,
    idGetter: (d) => d.idKey,
    mergeDuration: Duration(milliseconds: config.streamCommitWindowMs),
  );
  final xDomains = List<int>.generate(cols, (i) => i, growable: false);
  final yDomains = List<int>.generate(rows, (i) => i, growable: false);

  final mark = _RangePatchCellMark(
    id: 'perf_stream_cell',
    dataProvider: provider,
    animation: AnimationSpec.none,
    tileCache: config.markTile,
    encoders: [
      Encoder.of(
        dim: Dim.x,
        fieldName: 'col',
        accessor: (d, _) => d.col,
        scale: ScaleSpec(
          type: ScaleType.band,
          domains: xDomains,
          innerPadding: 0,
          outerPadding: 0,
        ),
      ),
      Encoder.of(
        dim: Dim.y,
        fieldName: 'row',
        accessor: (d, _) => d.row,
        scale: ScaleSpec(
          type: ScaleType.band,
          domains: yDomains,
          innerPadding: 0,
          outerPadding: 0,
        ),
      ),
      Encoder.of(
        dim: Dim.style,
        fieldName: 'style',
        accessor: (d, _) => styles[d.colorIdx],
      ),
    ],
  );
  sw.stop();

  final option = ChartOption(
    marks: [mark],
    coord: [
      Cartesian(
        padding: const EdgeInsets.all(12),
        axisStyles: const [
          AxisSpec.ofX(enable: false),
          AxisSpec.ofY(enable: false),
        ],
      ),
    ],
    legend: const Legend(show: false),
    toolTip: null,
    animation: AnimationSpec.none,
    interactions: const [],
    advanceConfig: _advanceConfig(config, onDrawStats),
  );
  return BuiltPerformanceScene(
    option: option,
    disposables: [provider],
    streamProvider: provider,
    streamCols: cols,
    streamRows: rows,
    logicalItemCount: data.length,
    dataBuildMs: sw.elapsedMicroseconds / 1000.0,
    pipelineSummary: 'DataBucket + UpdateScheduler',
  );
}

BuiltPerformanceScene _buildHierarchyTree(
  PerformanceConfig config,
  DrawStatsCallback onDrawStats,
) {
  final sw = Stopwatch()..start();
  final tree = generateHierarchyTree(
    config.treeNodeCount,
    branchFactor: config.treeBranchFactor,
  );
  final nodeStyles = _fillStyles(config, perfSolidPalette);
  final provider = ConstTreeDataProvider<PerfTreeItem>(
    tree,
    idGetter: (node) => node.data.id,
  );
  final depthLimit = config.maxVisibleDepth > 0 ? config.maxVisibleDepth : null;

  if (config.treeLayoutKind == TreeLayoutKind.d3Tree) {
    const markId = 'perf_tree_d3';
    final edgePaint = PaintStyle.stroke(
      strokeColor: const Color(
        0xFF94A3B8,
      ).withValues(alpha: config.lineOpacity),
    );
    final mark = TreeMark<PerfTreeItem>(
      id: markId,
      dataProvider: provider,
      layout: TreeD3Layout<PerfTreeItem>(
        direction: Direction.ttb,
        useNodeSize: true,
        nodeGap: 14,
        levelGap: 68,
        nodeSize: const Size.square(6),
        lineStyle: const NormalLineStyle(),
      ),
      tileCache: config.markTile,
      animation: AnimationSpec.none,
      minSubtreeExtent: config.minSubtreeExtent,
      maxVisibleDepth: depthLimit,
      edgeStyle: (_) => edgePaint,
      encoders: [
        Encoder.of(
          dim: Dim.style,
          fieldName: 'style',
          accessor: (node, _) =>
              nodeStyles[node.data.colorIdx % nodeStyles.length],
        ),
      ],
      label: _buildBudgetLabel(config, (e) {
        if (e is! LeafElement) return null;
        final origin = e.datum.origin;
        return origin is TreeNode<PerfTreeItem> ? origin.data.name : null;
      }),
    );
    sw.stop();
    final option = ChartOption(
      marks: [mark],
      coord: [CustomCoord(flingBehavior: FlingBehavior.fling)],
      legend: const Legend(show: false),
      toolTip: null,
      animation: AnimationSpec.none,
      interactions: [
        CoordPanInteraction(
          enableXDrag: true,
          enableYDrag: true,
          xFling: true,
          yFling: true,
        ),
        CoordZoomInteraction(enableX: true, enableY: true, allowLessOne: true),
        TreeExpandCollapseInteraction<PerfTreeItem>(markId: markId),
      ],
      advanceConfig: _advanceConfig(config, onDrawStats),
    );
    return BuiltPerformanceScene(
      option: option,
      disposables: [provider],
      logicalItemCount: config.treeNodeCount,
      dataBuildMs: sw.elapsedMicroseconds / 1000.0,
      pipelineSummary:
          'TreeMark + WorldPictureCache + LOD(${config.minSubtreeExtent.toStringAsFixed(0)}px / 深度${depthLimit ?? '不限'})',
    );
  }

  const markId = 'perf_tree_map';
  final mark = TreeMapMark<PerfTreeItem>(
    id: markId,
    dataProvider: provider,
    transformLayout: RectTreeMapLayout<PerfTreeItem>(
      layout: const BinaryLayout<PerfTreeItem>(),
      valueFun: (node) => node.data.value,
      paddingInner: (_) => config.treeMapPadding,
    ),
    onlyDrawLeaf: true,
    maxVisibleDepth: depthLimit,
    tileCache: config.markTile,
    animation: AnimationSpec.none,
    encoders: [
      Encoder.of(
        dim: Dim.style,
        fieldName: 'style',
        accessor: (node, _) =>
            nodeStyles[node.data.colorIdx % nodeStyles.length],
      ),
    ],
    label: _buildBudgetLabel(config, (e) {
      if (e is! LeafElement) return null;
      final origin = e.datum.origin;
      return origin is TreeNode<PerfTreeItem> ? origin.data.name : null;
    }),
  );
  sw.stop();
  final option = ChartOption(
    marks: [mark],
    coord: [CustomCoord(flingBehavior: FlingBehavior.fling)],
    legend: const Legend(show: false),
    toolTip: null,
    animation: AnimationSpec.none,
    interactions: [
      CoordPanInteraction(
        enableXDrag: true,
        enableYDrag: true,
        xFling: true,
        yFling: true,
      ),
      CoordZoomInteraction(enableX: true, enableY: true, allowLessOne: true),
      DrillDownInteraction<PerfTreeItem>(markId: markId),
    ],
    advanceConfig: _advanceConfig(config, onDrawStats),
  );
  return BuiltPerformanceScene(
    option: option,
    disposables: [provider],
    logicalItemCount: config.treeNodeCount,
    dataBuildMs: sw.elapsedMicroseconds / 1000.0,
    pipelineSummary: 'TreeMapMark + 深度裁剪(${depthLimit ?? '不限'}) + 点击下钻 / Esc返回',
  );
}

BuiltPerformanceScene _buildNetworkGraph(
  PerformanceConfig config,
  DrawStatsCallback onDrawStats,
) {
  final sw = Stopwatch()..start();
  const markId = 'perf_graph_mark';
  final graph = generatePerfGraph(config.graphNodeCount, config.graphAvgDegree);
  final provider = ConstGraphDataProvider<PerfGraphNode, double>(graph);
  final nodeStyles = _fillStyles(config, perfSolidPalette);
  final edgeStyle = PaintStyle.stroke(
    strokeColor: const Color(0xFF94A3B8).withValues(alpha: config.lineOpacity),
  );

  final GraphLayout<PerfGraphNode, double, LayoutAttr, LayoutAttr> layout;
  final String modeText;
  if (config.graphLayoutKind == GraphLayoutKind.forceDirected) {
    layout = GraphForceDirectedLayout<PerfGraphNode, double>(
      linkDistance: 44,
      repulsion: 850,
      gravity: 0.12,
      theta: config.forceTheta,
      maxIterations: config.forceMaxIterations,
      fpsRatio: 60,
      maxFrameBudget: Duration(milliseconds: config.forceFrameBudgetMs),
      nodeSizeFun: (_) => const Size.square(7),
    );
    modeText =
        'ForceDirected(预算${config.forceFrameBudgetMs}ms) + HashGridStore';
  } else {
    final side = math.sqrt(config.graphNodeCount).ceil();
    layout = GraphGridLayout<PerfGraphNode, double>(
      rows: side,
      cols: side,
      fullCanvas: true,
      nodeSizeFun: (_) => const Size.square(8),
    );
    modeText = 'StaticGrid + RTree + 单点拖拽局部更新';
  }

  final mark = GraphMark<PerfGraphNode, double>(
    id: markId,
    layout: layout,
    dataProvider: provider,
    animation: AnimationSpec.none,
    tileCache: config.markTile,
    edgeStyle: (_) => edgeStyle,
    encoders: [
      Encoder.valueOf(dim: Dim.shape, value: ShapeSpec.circle),
      Encoder.of(
        dim: Dim.style,
        fieldName: 'group',
        accessor: (vertex, _) =>
            nodeStyles[(vertex.data?.group ?? 0) % nodeStyles.length],
      ),
    ],
    label: _buildBudgetLabel(config, (e) {
      if (e is! LeafElement) return null;
      final origin = e.datum.origin;
      return origin is Vertex<PerfGraphNode>
          ? (origin.data?.label ?? origin.id)
          : null;
    }),
  );
  sw.stop();

  final option = ChartOption(
    marks: [mark],
    coord: [CustomCoord(flingBehavior: FlingBehavior.fling)],
    legend: const Legend(show: false),
    toolTip: null,
    animation: AnimationSpec.none,
    interactions: [
      if (config.enableNodeDrag)
        GNodePinInteraction<PerfGraphNode, double>(
          markId: markId,
          enableDrag: true,
          pinOnDragEnd: false,
          toggleOnTap: false,
        ),
      CoordPanInteraction(
        enableXDrag: true,
        enableYDrag: true,
        xFling: true,
        yFling: true,
      ),
      CoordZoomInteraction(enableX: true, enableY: true, allowLessOne: true),
    ],
    advanceConfig: _advanceConfig(config, onDrawStats),
  );
  final edgeCount = graph.edgeIterator.length;
  return BuiltPerformanceScene(
    option: option,
    disposables: [provider],
    logicalItemCount: graph.vertexCount + edgeCount,
    dataBuildMs: sw.elapsedMicroseconds / 1000.0,
    pipelineSummary:
        'GraphMark($modeText) · ${graph.vertexCount}点 / $edgeCount边',
  );
}

Future<BuiltPerformanceScene> _buildMillionSeries(
  PerformanceConfig config,
  DrawStatsCallback onDrawStats,
) async {
  final sw = Stopwatch()..start();
  final count = config.seriesPointCount;
  final background = config.seriesGenerateInBackground && !kIsWeb;
  final seriesData = background
      ? await compute(
          generateSeriesPoints,
          count,
          debugLabel: 'graviz-perf-series',
        )
      : generateSeriesPoints(count);
  final provider = ConstDataProvider<SeriesPointDatum>(
    seriesData,
    idGetter: (d) => '${d.x}',
  );

  final transforms = <MarkTransform>[];
  final strategy = switch (config.seriesSampleMode) {
    SeriesSampleMode.lttb => SampleStrategy.lttb,
    SeriesSampleMode.min => SampleStrategy.min,
    SeriesSampleMode.max => SampleStrategy.max,
    SeriesSampleMode.median => SampleStrategy.median,
    SeriesSampleMode.first => SampleStrategy.first,
    SeriesSampleMode.last => SampleStrategy.last,
    SeriesSampleMode.none => null,
  };
  if (strategy != null) {
    transforms.add(
      SampleMarkTransform(
        strategy: strategy,
        thresholds: config.seriesSampleThreshold,
        groupBy: const [],
      ),
    );
  }

  final strokeColor = const Color(
    0xFF2563EB,
  ).withValues(alpha: config.lineOpacity);

  final mark = LineMark<SeriesPointDatum>(
    id: 'perf_million_series',
    dataProvider: provider,
    animation: AnimationSpec.none,
    tileCache: config.markTile,
    transforms: transforms,
    encoders: [
      Encoder.of(
        dim: Dim.x,
        fieldName: 'x',
        accessor: (d, _) => d.x,
        scale: ScaleSpec(type: ScaleType.linear, domains: [0, count - 1]),
      ),
      Encoder.of(
        dim: Dim.y,
        fieldName: 'y',
        accessor: (d, _) => d.y,
        scale: const ScaleSpec(type: ScaleType.linear, domains: [0, 210]),
      ),
      Encoder.valueOf(
        dim: Dim.style,
        value: PaintStyle.stroke(strokeColor: strokeColor, strokeWidth: 1.4),
      ),
    ],
  );
  sw.stop();

  final option = ChartOption(
    marks: [mark],
    coord: [
      Cartesian(
        flingBehavior: FlingBehavior.fling,
        padding: const EdgeInsets.fromLTRB(44, 16, 16, 36),
        sliders: [
          SliderSpec.x(
            pageRatio: 0.02,
            initValue: [0.0, config.seriesVisiblePercent.clamp(2, 100) / 100],
          ),
        ],
      ),
    ],
    legend: const Legend(show: false),
    toolTip: null,
    animation: AnimationSpec.none,
    interactions: [
      CoordPanInteraction(
        enableXDrag: true,
        enableYDrag: false,
        xFling: true,
        yFling: false,
      ),
      CoordZoomInteraction(enableX: true, enableY: false, allowLessOne: true),
      SliderWheel(
        x: SliderWheelDirection.always,
        y: SliderWheelDirection.never,
      ),
    ],
    advanceConfig: _advanceConfig(config, onDrawStats),
  );
  return BuiltPerformanceScene(
    option: option,
    disposables: [provider],
    logicalItemCount: count,
    dataBuildMs: sw.elapsedMicroseconds / 1000.0,
    pipelineSummary:
        '${background ? '后台生成' : '主线程生成'} + LineMark + '
        '${strategy == null ? '原始全量绘制' : '${config.seriesSampleMode.label}(${config.seriesSampleThreshold})'}',
  );
}
