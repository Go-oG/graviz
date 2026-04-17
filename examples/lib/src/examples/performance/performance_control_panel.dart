import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:material_ui/material_ui.dart' hide Align, Tooltip;

import 'performance_config.dart';

class PerformanceControlPanel extends StatelessWidget {
  final PerformanceConfig config;
  final ValueChanged<PerformanceConfig> onChanged;
  final VoidCallback onRebuildScene;
  final VoidCallback onResetViewport;
  final VoidCallback onStepStream;

  const PerformanceControlPanel({
    super.key,
    required this.config,
    required this.onChanged,
    required this.onRebuildScene,
    required this.onResetViewport,
    required this.onStepStream,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
      children: [
        _sectionTitle('压测场景'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final s in PerformanceScene.values)
              ChoiceChip(
                label: Text(s.label, style: const TextStyle(fontSize: 12)),
                selected: config.scene == s,
                visualDensity: VisualDensity.compact,
                onSelected: (selected) {
                  if (selected && s != config.scene) {
                    onChanged(
                      config.copyWith(
                        scene: s,
                        customItemCount: 0,
                        customGridCols: 0,
                        customGridRows: 0,
                      ),
                    );
                  }
                },
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          config.scene.subtitle,
          style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
        ),
        const SizedBox(height: 12),
        _sectionTitle('数据规模 · ${config.currentScaleSummary}'),
        const SizedBox(height: 6),
        SegmentedButton<ScaleTier>(
          showSelectedIcon: false,
          style: ButtonStyle(
            visualDensity: VisualDensity.compact,
            textStyle: WidgetStateProperty.all(const TextStyle(fontSize: 11)),
          ),
          segments: [
            for (final tier in ScaleTier.values)
              ButtonSegment(value: tier, label: Text(tier.label)),
          ],
          selected: {config.tier},
          onSelectionChanged: (set) => onChanged(
            config.copyWith(
              tier: set.first,
              customItemCount: 0,
              customGridCols: 0,
              customGridRows: 0,
            ),
          ),
        ),
        const SizedBox(height: 12),
        _WorkloadEditor(
          key: ValueKey((
            config.scene,
            config.usesGrid,
            config.tier,
            config.itemCountLimit,
            config.customItemCount,
            config.customGridCols,
            config.customGridRows,
          )),
          config: config,
          onChanged: onChanged,
        ),
        const SizedBox(height: 14),
        _sectionTitle('场景参数'),
        const SizedBox(height: 4),
        ..._buildSceneSpecificControls(),
        const SizedBox(height: 14),
        _sectionTitle('渲染与瓦片缓存'),
        _switchTile(
          '启用瓦片缓存 (markTile)',
          '静态漫游命中分页 Atlas / 世界瓦片',
          config.markTile,
          (v) => onChanged(config.copyWith(markTile: v)),
        ),
        if (config.markTile) ...[
          _switchTile(
            '透视瓦片与脏区 (drawTileArea)',
            '高亮展示分页瓦片及局部重绘边界',
            config.drawTileArea,
            (v) => onChanged(config.copyWith(drawTileArea: v)),
          ),
          _dropdownRow<int>(
            label: '最大缓存瓦片数',
            value: config.markMaxCacheTiles,
            items: const [8, 32, 64, 128, 256, 512, 1024],
            itemLabel: (v) => '$v 块',
            onChanged: (v) => onChanged(config.copyWith(markMaxCacheTiles: v)),
          ),
        ],
        const SizedBox(height: 10),
        _sectionTitle('合批与绘制样式'),
        if (config.scene != PerformanceScene.millionSeries) ...[
          _dropdownRow<int>(
            label: '色板颜色数',
            value: config.batchColorCount == 0
                ? 0
                : config.effectiveBatchColorCount,
            items: [
              0,
              1,
              2,
              4,
              8,
              if (config.batchColorLimit > 8) ...[10, 16, 32],
            ],
            itemLabel: (v) =>
                v == 0 ? '默认（${config.usesGrid ? 10 : 8} 色）' : '$v 色',
            onChanged: (v) => onChanged(config.copyWith(batchColorCount: v)),
          ),
          if (config.scene == PerformanceScene.spatialCanvas)
            _switchTile(
              '按颜色排列图元',
              '关闭后按原始数据顺序绘制',
              config.sortByColor,
              (v) => onChanged(config.copyWith(sortByColor: v)),
            ),
          _CommitSlider(
            label: '填充不透明度',
            valueLabel: (v) => '${(v * 100).round()}%',
            value: config.fillOpacity,
            min: 0.1,
            max: 1,
            divisions: 18,
            onChanged: (v) => onChanged(config.copyWith(fillOpacity: v)),
          ),
          _CommitSlider(
            label: '描边宽度',
            valueLabel: (v) => v == 0 ? '关闭' : '${v.toStringAsFixed(1)} px',
            value: config.outlineWidth,
            min: 0,
            max: 3,
            divisions: 15,
            onChanged: (v) => onChanged(config.copyWith(outlineWidth: v)),
          ),
        ],
        if (config.supportsLineOpacity)
          _CommitSlider(
            label: '线条不透明度',
            valueLabel: (v) => '${(v * 100).round()}%',
            value: config.lineOpacity,
            min: 0.1,
            max: 1,
            divisions: 18,
            onChanged: (v) => onChanged(config.copyWith(lineOpacity: v)),
          ),
        if (config.supportsLabels) ...[
          const SizedBox(height: 10),
          _sectionTitle('标签预算 (DataLabel)'),
          _switchTile(
            '显示图元标签',
            '测试标签绘制及可见数量预算',
            config.enableLabel,
            (v) => onChanged(config.copyWith(enableLabel: v)),
          ),
          if (config.enableLabel) ...[
            _CommitSlider(
              label: '最大标签数',
              valueLabel: (v) => v == 0 ? '不限' : '${v.round()}',
              value: config.maxVisibleLabels.toDouble(),
              min: 0,
              max: 400,
              divisions: 20,
              onChanged: (v) =>
                  onChanged(config.copyWith(maxVisibleLabels: v.round())),
            ),
            _CommitSlider(
              label: '最小可见缩放',
              valueLabel: (v) => '${v.toStringAsFixed(1)}x',
              value: config.minLabelScale,
              min: 0,
              max: 4,
              divisions: 16,
              onChanged: (v) => onChanged(config.copyWith(minLabelScale: v)),
            ),
          ],
        ],
        const SizedBox(height: 10),
        _sectionTitle('性能监测'),
        _switchTile(
          '显示 HUD',
          '显示帧耗时、数据规模和实时流速率',
          config.showHud,
          (v) => onChanged(config.copyWith(showHud: v)),
        ),
        if (config.showHud)
          _dropdownRow<int>(
            label: '帧预算参考频率',
            value: config.targetFrameRate,
            items: const [30, 60, 90, 120, 144],
            itemLabel: (v) => '$v Hz',
            onChanged: (v) => onChanged(config.copyWith(targetFrameRate: v)),
          ),
        _switchTile(
          '采样 Canvas 绘制指令',
          '收集 CanvasCounter、绘制耗时和可见图元数',
          config.collectDrawStats,
          (v) => onChanged(config.copyWith(collectDrawStats: v)),
        ),

        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onResetViewport,
                icon: const Icon(Icons.center_focus_strong, size: 16),
                label: const Text('重置视口', style: TextStyle(fontSize: 12)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                onPressed: onRebuildScene,
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('重载压测', style: TextStyle(fontSize: 12)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  List<Widget> _buildSceneSpecificControls() {
    return switch (config.scene) {
      PerformanceScene.spatialCanvas => [
        _dropdownRow<SpatialMarkKind>(
          label: '几何标记',
          value: config.spatialMarkKind,
          items: SpatialMarkKind.values,
          itemLabel: (v) => v.label,
          onChanged: (v) => onChanged(config.copyWith(spatialMarkKind: v)),
        ),
        if (config.spatialMarkKind == SpatialMarkKind.point) ...[
          _dropdownRow<SpatialDistribution>(
            label: '散点分布',
            value: config.spatialDistribution,
            items: SpatialDistribution.values,
            itemLabel: (v) => v.label,
            onChanged: (v) =>
                onChanged(config.copyWith(spatialDistribution: v)),
          ),
          _dropdownRow<double>(
            label: '散点直径',
            value: config.spatialPointSize,
            items: const [0, 2, 4, 6, 8, 12],
            itemLabel: (v) => v == 0 ? '随规模调整' : '${v.toStringAsFixed(0)} px',
            onChanged: (v) => onChanged(config.copyWith(spatialPointSize: v)),
          ),
        ],
        _CommitSlider(
          label: '初始缩放 (触发分页)',
          valueLabel: (v) => '${v.toStringAsFixed(1)}x',
          value: config.initialZoom,
          min: 1.0,
          max: 12.0,
          divisions: 22,
          onChanged: (v) => onChanged(config.copyWith(initialZoom: v)),
        ),
        _switchTile(
          '悬停高亮 + Tooltip',
          '测试 RTree 命中检测与局部脏区重绘',
          config.enableHoverHighlight,
          (v) => onChanged(config.copyWith(enableHoverHighlight: v)),
        ),
      ],
      PerformanceScene.realtimeStream => [
        _switchTile(
          '运行实时刷写',
          '热开关，不重建 ChartOption',
          config.streamRunning,
          (v) => onChanged(config.copyWith(streamRunning: v)),
        ),
        _dropdownRow<StreamUpdateMode>(
          label: '更新路径对照',
          value: config.streamUpdateMode,
          items: StreamUpdateMode.values,
          itemLabel: (v) => v.label,
          onChanged: (v) => onChanged(config.copyWith(streamUpdateMode: v)),
        ),
        _dropdownRow<StreamUpdatePattern>(
          label: '刷写位置',
          value: config.streamUpdatePattern,
          items: StreamUpdatePattern.values,
          itemLabel: (v) => v.label,
          onChanged: (v) => onChanged(config.copyWith(streamUpdatePattern: v)),
        ),
        _dropdownRow<int>(
          label: '目标推送频率',
          value: config.streamFps,
          items: const [5, 10, 20, 30, 60, 90, 120],
          itemLabel: (v) => '$v Hz',
          onChanged: (v) => onChanged(config.copyWith(streamFps: v)),
        ),
        _dropdownRow<int>(
          label: '每批改写单元数',
          value: config.streamBatchSize,
          items: const [1, 50, 200, 500, 1000, 2500, 5000, 0],
          itemLabel: (v) => v == 0 ? '全矩阵' : '$v 格',
          onChanged: (v) => onChanged(config.copyWith(streamBatchSize: v)),
        ),
        Text(
          '实际每批 ${config.effectiveStreamBatchSize} 格',
          style: const TextStyle(fontSize: 11),
        ),
        _dropdownRow<int>(
          label: '数据提交合并窗口',
          value: config.streamCommitWindowMs,
          items: const [0, 8, 16, 33, 66],
          itemLabel: (v) => v == 0 ? '微任务' : '$v ms',
          onChanged: (v) => onChanged(config.copyWith(streamCommitWindowMs: v)),
        ),
        if (!config.streamRunning)
          OutlinedButton(onPressed: onStepStream, child: const Text('刷写一批')),
      ],
      PerformanceScene.hierarchyTree => [
        _dropdownRow<TreeLayoutKind>(
          label: '层级布局',
          value: config.treeLayoutKind,
          items: TreeLayoutKind.values,
          itemLabel: (v) => v.label,
          onChanged: (v) => onChanged(config.copyWith(treeLayoutKind: v)),
        ),
        _dropdownRow<int>(
          label: '每节点分支数',
          value: config.treeBranchFactor,
          items: const [0, 2, 4, 8, 16],
          itemLabel: (v) => v == 0 ? '随深度变化' : '$v',
          onChanged: (v) => onChanged(config.copyWith(treeBranchFactor: v)),
        ),
        if (config.treeLayoutKind == TreeLayoutKind.d3Tree)
          _CommitSlider(
            label: 'LOD 最小子树像素',
            valueLabel: (v) => v <= 0 ? '关闭' : '${v.toStringAsFixed(0)} px',
            value: config.minSubtreeExtent,
            min: 0,
            max: 24,
            divisions: 12,
            onChanged: (v) => onChanged(config.copyWith(minSubtreeExtent: v)),
          )
        else
          _dropdownRow<double>(
            label: '矩形内部间距',
            value: config.treeMapPadding,
            items: const [0, 1, 2, 4],
            itemLabel: (v) => '${v.toStringAsFixed(0)} px',
            onChanged: (v) => onChanged(config.copyWith(treeMapPadding: v)),
          ),
        _CommitSlider(
          label: '最大可见深度',
          valueLabel: (v) => v == 0 ? '不限' : '${v.round()} 层',
          value: config.maxVisibleDepth.toDouble(),
          min: 0,
          max: 12,
          divisions: 12,
          onChanged: (v) =>
              onChanged(config.copyWith(maxVisibleDepth: v.round())),
        ),
      ],
      PerformanceScene.networkGraph => [
        _dropdownRow<GraphLayoutKind>(
          label: '图布局模式',
          value: config.graphLayoutKind,
          items: GraphLayoutKind.values,
          itemLabel: (v) => v.label,
          onChanged: (v) => onChanged(config.copyWith(graphLayoutKind: v)),
        ),
        _dropdownRow<int>(
          label: '目标平均度',
          value: config.graphAvgDegree,
          items: const [1, 2, 3, 5, 8, 12, 16],
          itemLabel: (v) => '均度 $v',
          onChanged: (v) => onChanged(config.copyWith(graphAvgDegree: v)),
        ),
        if (config.graphLayoutKind == GraphLayoutKind.forceDirected) ...[
          _CommitSlider(
            label: '单帧迭代预算',
            valueLabel: (v) => '${v.round()} ms',
            value: config.forceFrameBudgetMs.toDouble(),
            min: 4,
            max: 20,
            divisions: 8,
            onChanged: (v) =>
                onChanged(config.copyWith(forceFrameBudgetMs: v.round())),
          ),
          _dropdownRow<int>(
            label: '最大迭代次数',
            value: config.forceMaxIterations,
            items: const [50, 100, 200, 400, 800],
            itemLabel: (v) => '$v 次',
            onChanged: (v) => onChanged(config.copyWith(forceMaxIterations: v)),
          ),
          _dropdownRow<double>(
            label: 'Barnes–Hut θ',
            value: config.forceTheta,
            items: const [0.4, 0.6, 0.85, 1, 1.2],
            itemLabel: (v) => '$v',
            onChanged: (v) => onChanged(config.copyWith(forceTheta: v)),
          ),
        ],
        _switchTile(
          '允许拖拽单节点',
          '静态模式触发局部索引与邻边更新',
          config.enableNodeDrag,
          (v) => onChanged(config.copyWith(enableNodeDrag: v)),
        ),
      ],
      PerformanceScene.millionSeries => [
        if (!kIsWeb)
          _switchTile(
            '后台生成数据',
            '使用 isolate 生成原始时序数据',
            config.seriesGenerateInBackground,
            (v) => onChanged(config.copyWith(seriesGenerateInBackground: v)),
          ),
        _dropdownRow<int>(
          label: '初始 X 轴可见范围',
          value: config.seriesVisiblePercent,
          items: const [2, 5, 20, 50, 100],
          itemLabel: (v) => '$v%',
          onChanged: (v) => onChanged(config.copyWith(seriesVisiblePercent: v)),
        ),
        _dropdownRow<SeriesSampleMode>(
          label: '降采样策略',
          value: config.seriesSampleMode,
          items: SeriesSampleMode.values,
          itemLabel: (v) => v.label,
          onChanged: (v) => onChanged(config.copyWith(seriesSampleMode: v)),
        ),
        if (config.seriesSampleMode != SeriesSampleMode.none)
          _dropdownRow<int>(
            label: '采样目标点数',
            value: config.seriesSampleThreshold,
            items: const [250, 500, 1000, 2000, 5000, 10000, 20000],
            itemLabel: (v) => '$v 点',
            onChanged: (v) =>
                onChanged(config.copyWith(seriesSampleThreshold: v)),
          ),
      ],
    };
  }

  Widget _sectionTitle(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: Color(0xFF0F172A),
      ),
    );
  }

  Widget _switchTile(
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF1E293B),
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          Transform.scale(
            scale: 0.8,
            child: Switch(value: value, onChanged: onChanged),
          ),
        ],
      ),
    );
  }

  Widget _dropdownRow<T>({
    required String label,
    required T value,
    required List<T> items,
    required String Function(T) itemLabel,
    required ValueChanged<T> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: Color(0xFF1E293B)),
            ),
          ),
          Flexible(
            flex: 2,
            child: DropdownButton<T>(
              value: value,
              isDense: true,
              isExpanded: true,
              style: const TextStyle(fontSize: 12, color: Color(0xFF0F172A)),
              items: [
                for (final item in {...items, value})
                  DropdownMenuItem<T>(
                    value: item,
                    child: Text(
                      itemLabel(item),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) {
                if (v != null) onChanged(v);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkloadEditor extends StatefulWidget {
  final PerformanceConfig config;
  final ValueChanged<PerformanceConfig> onChanged;

  const _WorkloadEditor({
    super.key,
    required this.config,
    required this.onChanged,
  });

  @override
  State<_WorkloadEditor> createState() => _WorkloadEditorState();
}

class _WorkloadEditorState extends State<_WorkloadEditor> {
  final _formKey = GlobalKey<FormState>();
  int _count = 0;
  int _cols = 0;
  int _rows = 0;

  void _apply() {
    final form = _formKey.currentState!;
    if (!form.validate()) return;
    form.save();
    FocusScope.of(context).unfocus();
    widget.onChanged(
      widget.config.copyWith(
        customItemCount: _count,
        customGridCols: _cols,
        customGridRows: _rows,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = widget.config;
    final (cols, rows) = config.tierGridDims;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (config.usesGrid)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _field(
                    '列数',
                    config.customGridCols,
                    cols,
                    config.gridDimensionLimit,
                    (v) => _cols = v,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _field(
                    '行数',
                    config.customGridRows,
                    rows,
                    config.gridDimensionLimit,
                    (v) => _rows = v,
                  ),
                ),
              ],
            )
          else
            _field(
              switch (config.scene) {
                PerformanceScene.hierarchyTree ||
                PerformanceScene.networkGraph => '节点数',
                _ => '点数',
              },
              config.customItemCount,
              config.tierItemCount,
              config.itemCountLimit,
              (v) => _count = v,
            ),
          const SizedBox(height: 4),
          const Text(
            '留空时使用档位默认值',
            style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
          ),
          OutlinedButton(onPressed: _apply, child: const Text('应用规模')),
        ],
      ),
    );
  }

  Widget _field(
    String label,
    int current,
    int defaultValue,
    int limit,
    ValueChanged<int> onSaved,
  ) {
    final min = widget.config.usesGrid
        ? PerformanceConfig.minGridDimension
        : PerformanceConfig.minItemCount;
    return TextFormField(
      initialValue: current == 0 ? '' : '${current.clamp(min, limit)}',
      style: const TextStyle(fontSize: 12),
      decoration: InputDecoration(
        isDense: true,
        labelText: label,
        hintText: '$defaultValue',
        floatingLabelBehavior: FloatingLabelBehavior.always,
        border: const OutlineInputBorder(),
      ),
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      onFieldSubmitted: (_) => _apply(),
      validator: (value) {
        if (value == null || value.isEmpty) return null;
        final number = int.tryParse(value);
        return number == null || number < min || number > limit
            ? '范围 $min–$limit'
            : null;
      },
      onSaved: (value) => onSaved(int.tryParse(value ?? '') ?? 0),
    );
  }
}

class _CommitSlider extends StatefulWidget {
  final String label;
  final String Function(double) valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  const _CommitSlider({
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  @override
  State<_CommitSlider> createState() => _CommitSliderState();
}

class _CommitSliderState extends State<_CommitSlider> {
  double? _preview;

  @override
  Widget build(BuildContext context) {
    final value = (_preview ?? widget.value).clamp(widget.min, widget.max);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ),
              Text(
                widget.valueLabel(value),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2563EB),
                ),
              ),
            ],
          ),
          SliderTheme(
            data: const SliderThemeData(
              trackHeight: 2.5,
              thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: RoundSliderOverlayShape(overlayRadius: 12),
            ),
            child: Slider(
              value: value,
              min: widget.min,
              max: widget.max,
              divisions: widget.divisions,
              onChanged: (v) => setState(() => _preview = v),
              onChangeEnd: (v) {
                setState(() => _preview = null);
                widget.onChanged(v);
              },
            ),
          ),
        ],
      ),
    );
  }
}
