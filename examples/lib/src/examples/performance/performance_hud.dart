import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' show FramePhase, FrameTiming;

import 'package:flutter/scheduler.dart';
import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart' hide Align, Tooltip;

import 'performance_stream_metrics.dart';

@immutable
final class PerformanceHudSnapshot {
  final double fps;
  final double uiP50Ms;
  final double uiP95Ms;
  final double rasterP50Ms;
  final double rasterP95Ms;
  final int overBudgetFrames;
  final int frameCount;
  final int targetFrameRate;
  final List<double> recentTotalMs;
  final CanvasDrawSnapshot drawStats;
  final bool collectsDrawStats;
  final double dataBuildMs;
  final double layoutMs;
  final int logicalItemCount;
  final int totalElements;
  final int visibleElements;
  final int tileCount;
  final double zoomScale;
  final StreamMetrics? streamMetrics;
  final String pipelineSummary;

  const PerformanceHudSnapshot({
    this.fps = 0,
    this.uiP50Ms = 0,
    this.uiP95Ms = 0,
    this.rasterP50Ms = 0,
    this.rasterP95Ms = 0,
    this.overBudgetFrames = 0,
    this.frameCount = 0,
    this.targetFrameRate = 60,
    this.recentTotalMs = const [],
    this.drawStats = const CanvasDrawSnapshot(),
    this.collectsDrawStats = true,
    this.dataBuildMs = 0,
    this.layoutMs = 0,
    this.logicalItemCount = 0,
    this.totalElements = 0,
    this.visibleElements = 0,
    this.tileCount = 0,
    this.zoomScale = 1.0,
    this.streamMetrics,
    this.pipelineSummary = '',
  });
}

/// 独立的遥测收集器：只更新 ValueNotifier，避免触发父页面或图表重建
final class PerformanceTelemetry {
  final ValueNotifier<PerformanceHudSnapshot> notifier = ValueNotifier(const PerformanceHudSnapshot());

  static const int _windowSize = 60;
  static const int _publishIntervalMicros = 200000;
  final Stopwatch _clock = Stopwatch()..start();
  final Queue<double> _uiWindow = Queue<double>();
  final Queue<double> _rasterWindow = Queue<double>();
  final Queue<double> _totalWindow = Queue<double>();
  final Queue<int> _frameTimestampsMicros = Queue<int>();

  CanvasDrawSnapshot _drawStats = const CanvasDrawSnapshot();
  ChartController? _pendingDrawController;
  bool _collectsDrawStats = true;
  double _dataBuildMs = 0;
  double _layoutMs = 0;
  int _logicalItemCount = 0;
  int _totalElements = 0;
  int _visibleElements = 0;
  int _tileCount = 0;
  double _zoomScale = 1.0;
  StreamMetrics? _streamMetrics;
  String _pipelineSummary = '';
  int _targetFrameRate = 60;

  int _nextPublishMicros = 0;
  bool _publishScheduled = false;
  bool _attached = false;
  bool _disposed = false;

  void configure({required bool enabled, required int targetFrameRate}) {
    if (_disposed) return;
    _targetFrameRate = targetFrameRate.clamp(1, 240);
    if (_attached != enabled) {
      _attached = enabled;
      if (enabled) {
        SchedulerBinding.instance.addTimingsCallback(_onTimings);
      } else {
        SchedulerBinding.instance.removeTimingsCallback(_onTimings);
        _pendingDrawController = null;
        _clearTimings();
      }
    }
    _publish(force: true);
    _nextPublishMicros = 0;
  }

  void resetMetrics({
    required int logicalItemCount,
    required double dataBuildMs,
    required String pipelineSummary,
    required bool collectsDrawStats,
  }) {
    _clearTimings();
    _drawStats = const CanvasDrawSnapshot();
    _pendingDrawController = null;
    _collectsDrawStats = collectsDrawStats;
    _layoutMs = 0;
    _totalElements = 0;
    _visibleElements = 0;
    _tileCount = 0;
    _zoomScale = 1.0;
    _streamMetrics = null;
    _logicalItemCount = logicalItemCount;
    _dataBuildMs = dataBuildMs;
    _pipelineSummary = pipelineSummary;
    _publish(force: true);
    _nextPublishMicros = 0;
  }

  void _clearTimings() {
    _uiWindow.clear();
    _rasterWindow.clear();
    _totalWindow.clear();
    _frameTimestampsMicros.clear();
  }

  void recordDrawStats(CanvasDrawSnapshot stats, ChartController controller) {
    if (!_attached || _disposed) return;
    _drawStats = stats;
    _pendingDrawController = controller;
    _publish();
  }

  void recordLayoutMs(double ms) {
    if (!_attached || _disposed) return;
    _layoutMs = ms;
    _publish();
  }

  void recordStreamMetrics(StreamMetrics? metrics) {
    if (_disposed) return;
    _streamMetrics = metrics;
    if (notifier.value.streamMetrics != metrics) _publish(force: true);
  }

  void _sampleRuntimeContext(ChartController controller) {
    final ctx = controller.context;
    if (ctx == null || ctx.isDisposed) return;

    var total = 0;
    var visible = 0;
    var tiles = 0;
    var scale = 1.0;
    for (final view in ctx.viewManager.markViewMap.values) {
      total += view.elementStore.elementAllCount;
      final visibleBox = view.visibleContentBox;
      if (visibleBox.isFinite && !visibleBox.isEmpty) {
        visible += view.elementStore.search(visibleBox).length;
      }
      if (view is TileMixin) {
        tiles += view.tileCount;
      }
      final coordView = view.coord;
      final cs = coordView.contentScale;
      final vpZoom = math.max(coordView.xViewPort.zoom, coordView.yViewPort.zoom);
      scale = math.max(scale, math.max(vpZoom, math.max(cs.dx.abs(), cs.dy.abs())));
    }

    _totalElements = total;
    _visibleElements = visible;
    _tileCount = tiles;
    _zoomScale = scale;
  }

  void _onTimings(List<FrameTiming> timings) {
    if (!_attached || _disposed || timings.isEmpty) return;
    for (final t in timings) {
      final uiMs = t.buildDuration.inMicroseconds / 1000.0;
      final rasterMs = t.rasterDuration.inMicroseconds / 1000.0;
      final totalMs = t.totalSpan.inMicroseconds / 1000.0;
      _push(_uiWindow, uiMs);
      _push(_rasterWindow, rasterMs);
      _push(_totalWindow, totalMs);
      _frameTimestampsMicros.addLast(t.timestampInMicroseconds(FramePhase.rasterFinish));
      while (_frameTimestampsMicros.length > _windowSize) {
        _frameTimestampsMicros.removeFirst();
      }
    }
    _publish();
  }

  void _push(Queue<double> q, double v) {
    q.addLast(v);
    while (q.length > _windowSize) {
      q.removeFirst();
    }
  }

  void _publish({bool force = false}) {
    if (!_attached || _disposed) return;
    if (!force && _clock.elapsedMicroseconds < _nextPublishMicros) return;

    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks || phase == SchedulerPhase.midFrameMicrotasks) {
      if (_publishScheduled) return;
      _publishScheduled = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _publishScheduled = false;
        _commitSnapshot();
      });
      return;
    }
    _commitSnapshot();
  }

  void _commitSnapshot() {
    if (!_attached || _disposed) return;
    _nextPublishMicros = _clock.elapsedMicroseconds + _publishIntervalMicros;
    final controller = _pendingDrawController;
    _pendingDrawController = null;
    if (controller != null) {
      _sampleRuntimeContext(controller);
    }

    var fps = 0.0;
    if (_frameTimestampsMicros.length >= 2) {
      final spanSec = (_frameTimestampsMicros.last - _frameTimestampsMicros.first) / 1e6;
      if (spanSec > 0.01) {
        fps = (_frameTimestampsMicros.length - 1) / spanSec;
      }
    }

    final uiSorted = _uiWindow.toList()..sort();
    final rasterSorted = _rasterWindow.toList()..sort();
    final budgetMs = 1000 / _targetFrameRate;
    var overBudget = 0;
    for (final v in _totalWindow) {
      if (v > budgetMs) overBudget++;
    }
    final recent = _totalWindow.length <= 40
        ? _totalWindow.toList(growable: false)
        : _totalWindow.skip(_totalWindow.length - 40).toList(growable: false);

    notifier.value = PerformanceHudSnapshot(
      fps: fps,
      uiP50Ms: _percentile(uiSorted, 0.5),
      uiP95Ms: _percentile(uiSorted, 0.95),
      rasterP50Ms: _percentile(rasterSorted, 0.5),
      rasterP95Ms: _percentile(rasterSorted, 0.95),
      overBudgetFrames: overBudget,
      frameCount: _totalWindow.length,
      targetFrameRate: _targetFrameRate,
      recentTotalMs: recent,
      drawStats: _drawStats,
      collectsDrawStats: _collectsDrawStats,
      dataBuildMs: _dataBuildMs,
      layoutMs: _layoutMs,
      logicalItemCount: _logicalItemCount,
      totalElements: _totalElements,
      visibleElements: _visibleElements,
      tileCount: _tileCount,
      zoomScale: _zoomScale,
      streamMetrics: _streamMetrics,
      pipelineSummary: _pipelineSummary,
    );
  }

  static double _percentile(List<double> sorted, double p) {
    if (sorted.isEmpty) return 0;
    final idx = ((sorted.length - 1) * p).round().clamp(0, sorted.length - 1);
    return sorted[idx];
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    if (_attached) {
      SchedulerBinding.instance.removeTimingsCallback(_onTimings);
      _attached = false;
    }
    notifier.dispose();
  }
}

class PerformanceHud extends StatefulWidget {
  final PerformanceTelemetry telemetry;
  final bool compact;

  const PerformanceHud({super.key, required this.telemetry, this.compact = false});

  @override
  State<PerformanceHud> createState() => _PerformanceHudState();
}

class _PerformanceHudState extends State<PerformanceHud> {
  bool _expanded = true;

  @override
  void initState() {
    super.initState();
    _expanded = !widget.compact;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PerformanceHudSnapshot>(
      valueListenable: widget.telemetry.notifier,
      builder: (context, snap, _) {
        final fpsRatio = snap.fps / snap.targetFrameRate;
        final fpsColor = snap.fps == 0
            ? const Color(0xFF94A3B8)
            : fpsRatio >= 0.9
            ? const Color(0xFF4ADE80)
            : fpsRatio >= 0.5
            ? const Color(0xFFFACC15)
            : const Color(0xFFF87171);

        return Material(
          color: const Color(0xD90F172A),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: _expanded ? (widget.compact ? 260 : 300) : null,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0x3394A3B8)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _expanded = !_expanded),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: fpsColor, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        snap.fps > 0 ? '${snap.fps.toStringAsFixed(0)} FPS' : '— FPS',
                        style: TextStyle(
                          color: fpsColor,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (snap.collectsDrawStats)
                        Text(
                          'Draw ${snap.drawStats.drawCallCount}',
                          style: const TextStyle(
                            color: Color(0xFF38BDF8),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      if (_expanded) const Spacer() else const SizedBox(width: 6),
                      Icon(_expanded ? Icons.unfold_less : Icons.unfold_more, color: const Color(0xFF94A3B8), size: 16),
                    ],
                  ),
                ),
                if (_expanded) ...[
                  const SizedBox(height: 6),
                  IgnorePointer(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _FrameSparkbar(values: snap.recentTotalMs, budgetMs: 1000 / snap.targetFrameRate),
                        const SizedBox(height: 6),
                        _HudRow(
                          'UI P50 / P95',
                          '${snap.uiP50Ms.toStringAsFixed(1)} / ${snap.uiP95Ms.toStringAsFixed(1)} ms',
                        ),
                        _HudRow(
                          'Raster P50 / P95',
                          '${snap.rasterP50Ms.toStringAsFixed(1)} / ${snap.rasterP95Ms.toStringAsFixed(1)} ms',
                        ),
                        _HudRow(
                          'Paint / Layout',
                          '${snap.collectsDrawStats ? snap.drawStats.paintDurationMs.toStringAsFixed(2) : '—'}'
                              ' / ${snap.layoutMs.toStringAsFixed(1)} ms',
                        ),
                        _HudRow('数据准备', '${snap.dataBuildMs.toStringAsFixed(1)} ms'),
                        _HudRow(
                          '超预算帧',
                          '${snap.overBudgetFrames} / ${snap.frameCount} · ${snap.targetFrameRate} Hz',
                          warn: snap.overBudgetFrames > 0,
                        ),
                        _HudRow('输入数据量', _compactNum(snap.logicalItemCount)),
                        if (snap.collectsDrawStats) ...[
                          const Divider(height: 10, color: Color(0x2294A3B8)),
                          _HudRow(
                            'Canvas 指令',
                            'RawPts ${snap.drawStats.drawRawPointsCount} · Path ${snap.drawStats.drawPathCount}',
                            highlight: snap.drawStats.drawRawPointsCount > 0 || snap.drawStats.drawPathCount > 0,
                          ),
                          _HudRow(
                            '缓存回放',
                            'Atlas ${snap.drawStats.drawAtlasCount} · Pic ${snap.drawStats.drawPictureCount}',
                            highlight: snap.drawStats.drawAtlasCount > 0 || snap.drawStats.drawPictureCount > 0,
                          ),
                          _HudRow(
                            '逐元/文本',
                            '单图元 ${snap.drawStats.individualPrimitiveCount} · 文字 ${snap.drawStats.drawParagraphCount}',
                            warn: snap.drawStats.individualPrimitiveCount > 500,
                          ),
                          _HudRow(
                            '图元 (可见/总)',
                            '${_compactNum(snap.visibleElements)} / ${_compactNum(snap.totalElements)}',
                          ),
                          _HudRow('瓦片 / 缩放', '${snap.tileCount} 块 · ${snap.zoomScale.toStringAsFixed(2)}x'),
                        ],
                        if (snap.streamMetrics case final stream?) ...[
                          const Divider(height: 10, color: Color(0x2294A3B8)),
                          _HudRow(
                            '实际应用速率',
                            '${_compactNum(stream.appliedCellsPerSecond)} 格/s · ${stream.appliedBatchesPerSecond} 批/s',
                            highlight: true,
                          ),
                          _HudRow(
                            '更新到绘制 P95',
                            stream.paintP95Ms == null ? '—' : '${stream.paintP95Ms!.toStringAsFixed(1)} ms',
                          ),
                          _HudRow(
                            '积压（应用/绘制）',
                            '${stream.pendingApply} / ${stream.pendingPaint} 批 · ${_compactNum(stream.pendingCells)} 格',
                            warn: stream.pendingCells > 0,
                          ),
                        ],
                        if (snap.pipelineSummary.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            snap.pipelineSummary,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  static String _compactNum(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 10000) return '${(n / 10000).toStringAsFixed(1)}w';
    return '$n';
  }
}

class _HudRow extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;
  final bool warn;

  const _HudRow(this.label, this.value, {this.highlight = false, this.warn = false});

  @override
  Widget build(BuildContext context) {
    final valueColor = warn
        ? const Color(0xFFF87171)
        : highlight
        ? const Color(0xFF34D399)
        : const Color(0xFFE2E8F0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        children: [
          Flexible(
            flex: 4,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10.5),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 6,
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: valueColor,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FrameSparkbar extends StatelessWidget {
  final List<double> values;
  final double budgetMs;

  const _FrameSparkbar({required this.values, required this.budgetMs});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 22,
      width: double.infinity,
      child: CustomPaint(painter: _SparkbarPainter(values, budgetMs)),
    );
  }
}

class _SparkbarPainter extends CustomPainter {
  final List<double> values;
  final double budgetMs;

  const _SparkbarPainter(this.values, this.budgetMs);

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = const Color(0x1F94A3B8);
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(3)), bg);

    final maxMs = budgetMs * 2.4;
    final refY = size.height * (1.0 - budgetMs / maxMs);
    canvas.drawLine(
      Offset(0, refY),
      Offset(size.width, refY),
      Paint()
        ..color = const Color(0x55FACC15)
        ..strokeWidth = 0.8,
    );

    if (values.isEmpty) return;
    final slotW = size.width / 40.0;
    final barPaint = Paint();
    final startIdx = math.max(0, 40 - values.length);
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      final h = ((v / maxMs).clamp(0.05, 1.0)) * size.height;
      barPaint.color = v <= budgetMs
          ? const Color(0xFF4ADE80)
          : v <= budgetMs * 2
          ? const Color(0xFFFACC15)
          : const Color(0xFFF87171);
      final left = (startIdx + i) * slotW + 0.5;
      canvas.drawRect(Rect.fromLTWH(left, size.height - h, math.max(1.0, slotW - 1.0), h), barPaint);
    }
  }

  @override
  bool shouldRepaint(_SparkbarPainter oldDelegate) =>
      !identical(oldDelegate.values, values) || oldDelegate.budgetMs != budgetMs;
}
