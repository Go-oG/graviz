import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart' as flutter show Align;
import 'package:graviz/graviz.dart' hide Align, Stack, Tooltip;
import 'package:material_ui/material_ui.dart' hide Align, Animation, Curve, Element, Tooltip;

import '../../model/base.dart';
import '../source_code.g.dart';
import 'performance_config.dart';
import 'performance_control_panel.dart';
import 'performance_data.dart';
import 'performance_hud.dart';
import 'performance_replay.dart';
import 'performance_scene_builder.dart';
import 'performance_stream_metrics.dart';

final performanceLabExample = ExampleItem.of(
  '极限性能实验室',
  'assets/previews/performance/performance_lab_page.png',
  sourceCode: exampleSources['performance/performance_lab_page.dart']!,
  builder: (_) => const PerformanceLabPage(),
);

class PerformanceLabPage extends StatefulWidget {
  final PerformanceConfig? initialConfig;

  const PerformanceLabPage({super.key, this.initialConfig});

  @override
  State<PerformanceLabPage> createState() => _PerformanceLabPageState();
}

class _PerformanceLabPageState extends State<PerformanceLabPage> {
  final ChartController _controller = ChartController();
  final PerformanceTelemetry _telemetry = PerformanceTelemetry();
  final Stopwatch _streamClock = Stopwatch()..start();
  final Stopwatch _layoutWatch = Stopwatch();
  final _replayResults = <ReplaySlot, PerformanceReplayResult>{};

  late PerformanceConfig _config = widget.initialConfig ?? performancePresets.first.config;
  BuiltPerformanceScene? _scene;
  EventSubscription? _lifecycleSub;
  Timer? _streamTimer;
  Timer? _streamMetricsTimer;
  PerformanceStreamMetrics? _streamMetrics;
  int? _laidOutStreamVersion;
  PerformanceReplay? _replay;
  ReplaySlot? _replaySlot;
  String? _buildError;

  bool _loading = true;
  bool _buildingScene = false;
  bool _panelVisible = true;
  int _buildRevision = 0;
  math.Random _streamRng = math.Random(2026);
  int _streamPhase = 0;
  int _streamCursor = 0;

  @override
  void initState() {
    super.initState();
    _telemetry.configure(enabled: _config.showHud, targetFrameRate: _config.targetFrameRate);
    _requestRebuild();
  }

  @override
  void dispose() {
    _streamTimer?.cancel();
    _streamMetricsTimer?.cancel();
    _replay?.dispose();
    _lifecycleSub?.dispose();
    _telemetry.dispose();
    _controller.dispose();
    _scene?.disposeResources();
    super.dispose();
  }

  void _requestRebuild({ReplaySlot? replaySlot}) {
    _buildRevision++;
    _stopReplay();
    _streamTimer?.cancel();
    _streamTimer = null;
    _stopStreamMetrics();
    _lifecycleSub?.dispose();
    _lifecycleSub = null;
    _layoutWatch.stop();
    setState(() {
      _loading = true;
      _buildError = null;
      _replaySlot = replaySlot;
    });
    if (!_buildingScene) {
      unawaited(_buildLatestScene());
    }
  }

  Future<void> _buildLatestScene() async {
    _buildingScene = true;
    try {
      while (mounted) {
        // 先绘制加载状态，后台任务完成后只构建最新选中的配置。
        await SchedulerBinding.instance.endOfFrame;
        if (!mounted) return;
        final revision = _buildRevision;
        try {
          final built = await buildPerformanceScene(
            _config,
            onDrawStats: (stats) {
              if (mounted && revision == _buildRevision && !_loading) {
                _replay?.recordDraws(stats);
                _telemetry.recordDrawStats(stats, _controller);
              }
            },
          );
          if (!mounted || revision != _buildRevision) {
            built.disposeResources();
            continue;
          }

          final previous = _scene;
          _telemetry.resetMetrics(
            logicalItemCount: built.logicalItemCount,
            dataBuildMs: built.dataBuildMs,
            pipelineSummary: built.pipelineSummary,
            collectsDrawStats: built.option.advanceConfig.onDrawStats != null,
          );
          _streamRng = math.Random(2026);
          _streamPhase = 0;
          _streamCursor = 0;
          setState(() {
            _scene = built;
            _loading = false;
          });

          SchedulerBinding.instance.addPostFrameCallback((_) {
            previous?.disposeResources();
            if (!mounted || revision != _buildRevision) return;
            _bindLifecycleMetrics();
            _syncStreamMetrics();
            _syncStreamTimer();
            _startReplayWhenReady();
          });
        } catch (error, stack) {
          if (!mounted || revision != _buildRevision) continue;
          debugPrint('性能场景构建失败：$error\n$stack');
          setState(() {
            _loading = false;
            _buildError = '构建压测场景失败';
            _replaySlot = null;
          });
        }
        return;
      }
    } finally {
      _buildingScene = false;
    }
  }

  void _bindLifecycleMetrics() {
    _lifecycleSub?.dispose();
    _lifecycleSub = _controller.listenerEvent<LifecycleEvent>((event) {
      switch (event.type) {
        case LifecycleType.beforeLayout:
          if (_config.showHud || _replay?.isMeasuring == true) {
            _layoutWatch
              ..reset()
              ..start();
          }
        case LifecycleType.afterLayout:
          if (_layoutWatch.isRunning) {
            _layoutWatch.stop();
            final ms = _layoutWatch.elapsedMicroseconds / 1000;
            _telemetry.recordLayoutMs(ms);
            _replay?.recordLayout(ms);
          }
          final streamMetrics = _streamMetrics;
          if (streamMetrics != null) {
            final manager = event.context.dataManager;
            final mark = event.option.marks.single;
            final frame = manager.markDataMap[mark];
            if (frame != null && manager.markElementStore.isSyncedWithFrame(mark, frame)) {
              _laidOutStreamVersion = frame.version;
              streamMetrics.applied(frame.version, _streamClock.elapsedMicroseconds);
            }
          }
        case LifecycleType.beforeRender:
          _replay?.beforePaint();
        case LifecycleType.afterRender:
          _replay?.afterPaint();
          final version = _laidOutStreamVersion;
          if (version != null) _streamMetrics?.painted(version, _streamClock.elapsedMicroseconds);
          _startReplayWhenReady();
        case LifecycleType.mount || LifecycleType.dispose:
          break;
      }
    });
  }

  void _onConfigChanged(PerformanceConfig next) {
    final prev = _config;
    _config = next;
    if (prev.streamUpdatePattern != next.streamUpdatePattern) _streamCursor = 0;
    if (prev.showHud != next.showHud || prev.targetFrameRate != next.targetFrameRate) {
      _telemetry.configure(enabled: next.showHud, targetFrameRate: next.targetFrameRate);
    }
    if (prev.needsChartRebuild(next)) {
      _requestRebuild();
    } else {
      if (prev.showHud != next.showHud) {
        _stopReplay(restoreLimits: true);
        _syncStreamMetrics();
      }
      setState(() {});
      if (prev.streamRunning != next.streamRunning || prev.streamFps != next.streamFps) {
        _syncStreamTimer();
      }
    }
  }

  void _syncStreamTimer() {
    _streamTimer?.cancel();
    _streamTimer = null;
    if (!_canUpdateStream || !_config.streamRunning) return;

    final period = Duration(microseconds: (Duration.microsecondsPerSecond / _config.streamFps.clamp(1, 120)).round());
    _streamTimer = Timer.periodic(period, (_) => _tickRealtimeStream());
  }

  bool get _canUpdateStream =>
      !_loading &&
      _buildError == null &&
      _config.scene == PerformanceScene.realtimeStream &&
      _scene?.streamProvider != null;

  void _stopStreamMetrics() {
    _streamMetricsTimer?.cancel();
    _streamMetricsTimer = null;
    _streamMetrics = null;
    _laidOutStreamVersion = null;
  }

  void _syncStreamMetrics() {
    _stopStreamMetrics();
    if (!_canUpdateStream || !_config.showHud) {
      _telemetry.recordStreamMetrics(null);
      return;
    }
    final metrics = _streamMetrics = PerformanceStreamMetrics();
    void publish() => _telemetry.recordStreamMetrics(metrics.snapshot(_streamClock.elapsedMicroseconds));
    publish();
    _streamMetricsTimer = Timer.periodic(const Duration(milliseconds: 200), (_) => publish());
  }

  void _tickRealtimeStream() {
    if (!_canUpdateStream) return;
    final scene = _scene!;
    final provider = scene.streamProvider!;
    if (provider.isEmpty) return;

    final metrics = _streamMetrics;
    final started = metrics == null ? 0 : _streamClock.elapsedMicroseconds;
    // DataBucket 只在提交时增加版本，当前合并窗口中的推送共用下一个版本。
    final version = provider.version + 1;

    final cols = scene.streamCols;
    final total = provider.length;
    final batchSize = _config.effectiveStreamBatchSize;
    final lastStart = total - batchSize;
    final start = switch (_config.streamUpdatePattern) {
      StreamUpdatePattern.random => _streamRng.nextInt(lastStart + 1),
      StreamUpdatePattern.sequential => _streamCursor.clamp(0, lastStart),
      StreamUpdatePattern.fixed => lastStart ~/ 2,
    };
    final end = start + batchSize;
    if (_config.streamUpdatePattern == StreamUpdatePattern.sequential) {
      _streamCursor = start == lastStart ? 0 : math.min(end, lastStart);
    }
    final paletteLen = _config.effectiveBatchColorCount;
    _streamPhase++;

    GridCellDatum cellAt(int idx) {
      final row = idx ~/ cols;
      final col = idx % cols;
      final wave = 0.5 + 0.45 * math.sin(col * 0.14 + _streamPhase * 0.22) * math.cos(row * 0.14 - _streamPhase * 0.17);
      final value = (wave * 100.0).clamp(0.0, 99.99);
      final colorIdx = (value * paletteLen / 100).floor();
      return GridCellDatum(id: idx, col: col, row: row, colorIdx: colorIdx, value: value);
    }

    if (_config.streamUpdateMode == StreamUpdateMode.rangePatch) {
      final replacements = List<GridCellDatum>.generate(batchSize, (offset) => cellAt(start + offset), growable: false);
      provider.replaceRange(start, end, replacements);
    } else {
      final current = provider.value.toList(growable: false);
      for (var idx = start; idx < end; idx++) {
        current[idx] = cellAt(idx);
      }
      provider.setData(current);
    }

    metrics?.submit(version: version, start: start, end: end, startMicros: started);
  }

  void _stopReplay({bool restoreLimits = false}) {
    _replay?.dispose(restoreLimits: restoreLimits);
    _replay = null;
    _replaySlot = null;
  }

  void _startReplayWhenReady() {
    final slot = _replaySlot;
    final context = _controller.context;
    if (slot == null || _replay != null || context == null || context.isDisposed) return;
    final coord = context.viewManager.coordViews.firstOrNull;
    if (coord == null || !coord.hasSize) return;
    final replay = _replay = PerformanceReplay(
      config: _config,
      coord: coord,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(this.context),
      onComplete: (result) => setState(() {
        _replayResults[slot] = result;
        _stopReplay();
      }),
    );
    // 视口会触发布局，等当前绘制回调完成再开始改动。
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(_replay, replay)) replay.start();
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _zoomBy(double factor) {
    final ctx = _controller.context;
    if (ctx == null || ctx.isDisposed) return;
    final enableY = ctx.option.marks.first is! LineMark;
    final seenCoords = <CoordView>{};
    for (final markView in ctx.viewManager.markViewMap.values) {
      final coordView = markView.coord;
      if (!seenCoords.add(coordView)) continue;
      coordView.viewport.batch(() {
        final nextX = (coordView.xViewPort.zoom * factor).clamp(
          coordView.xViewPort.minZoom,
          coordView.xViewPort.maxZoom,
        );
        coordView.xViewPort.zoomAtView(nextX);
        if (enableY) {
          final nextY = (coordView.yViewPort.zoom * factor).clamp(
            coordView.yViewPort.minZoom,
            coordView.yViewPort.maxZoom,
          );
          coordView.yViewPort.zoomAtView(nextY);
        }
      });
    }
  }

  void _resetViewport() {
    if (_replaySlot != null) return;
    final ctx = _controller.context;
    if (ctx == null || ctx.isDisposed) return;
    final seenCoords = <CoordView>{};
    for (final markView in ctx.viewManager.markViewMap.values) {
      final coordView = markView.coord;
      if (!seenCoords.add(coordView)) continue;
      coordView.viewport.batch(() {
        coordView.xViewPort.reset();
        coordView.yViewPort.reset();
      });
    }
  }

  void _openMobileSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (_, setModalState) {
            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetCtx).bottom),
              child: SafeArea(
                top: false,
                child: SizedBox(
                  height: MediaQuery.sizeOf(sheetCtx).height * 0.72,
                  child: PerformanceControlPanel(
                    config: _config,
                    onChanged: (next) {
                      _onConfigChanged(next);
                      setModalState(() {});
                    },
                    onRebuildScene: _requestRebuild,
                    onResetViewport: _resetViewport,
                    onStepStream: _tickRealtimeStream,
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 880;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildTopBar(compact),
              const Divider(height: 1, color: Color(0xFFE5E8EF)),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _buildViewport(compact)),
                    if (!compact && _panelVisible) ...[
                      const VerticalDivider(width: 1, color: Color(0xFFE5E8EF)),
                      SizedBox(
                        width: 316,
                        child: ColoredBox(
                          color: const Color(0xFFFAFBFD),
                          child: PerformanceControlPanel(
                            config: _config,
                            onChanged: _onConfigChanged,
                            onRebuildScene: _requestRebuild,
                            onResetViewport: _resetViewport,
                            onStepStream: _tickRealtimeStream,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTopBar(bool compact) {
    return Container(
      color: const Color(0xFFF8FAFC),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final preset in performancePresets) ...[
                    ActionChip(
                      avatar: const Icon(Icons.bolt, size: 14, color: Color(0xFF2563EB)),
                      label: Text('${preset.title} · ${preset.tag}', style: const TextStyle(fontSize: 11.5)),
                      visualDensity: VisualDensity.compact,
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: Color(0xFFDDE3EE)),
                      onPressed: () => _onConfigChanged(preset.config),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
          ),
          if (kDebugMode && !compact) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFF59E0B)),
              ),
              child: const Text(
                'Debug 模式 · 测极限请用 --profile',
                style: TextStyle(fontSize: 11, color: Color(0xFF92400E), fontWeight: FontWeight.w600),
              ),
            ),
          ],
          const SizedBox(width: 6),
          if (compact)
            FilledButton.tonalIcon(
              onPressed: _replaySlot == null ? _openMobileSheet : null,
              icon: const Icon(Icons.tune, size: 16),
              label: const Text('参数', style: TextStyle(fontSize: 12)),
            )
          else
            IconButton(
              onPressed: _replaySlot != null ? null : () => setState(() => _panelVisible = !_panelVisible),
              icon: Icon(_panelVisible ? Icons.chevron_right : Icons.tune, size: 20),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            ),
        ],
      ),
    );
  }

  Widget _buildViewport(bool compact) {
    final scene = _scene;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (scene != null)
          IgnorePointer(
            ignoring: _replaySlot != null,
            child: RepaintBoundary(child: Chart(scene.option, controller: _controller)),
          ),
        if (_loading || _buildError != null)
          Container(
            color: const Color(0xAAFFFFFF),
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_loading) ...[
                  const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.6)),
                  const SizedBox(height: 10),
                  Text('正在构建 ${_config.currentScaleSummary}…'),
                ] else ...[
                  Text(_buildError!),
                  TextButton(onPressed: _requestRebuild, child: const Text('重试')),
                ],
              ],
            ),
          ),
        if (_config.showHud && !_loading && _buildError == null)
          Positioned(
            top: 10,
            left: 10,
            child: RepaintBoundary(
              child: PerformanceHud(telemetry: _telemetry, compact: compact),
            ),
          ),
        if (_config.scene == PerformanceScene.spatialCanvas)
          Positioned(
            left: 10,
            right: compact ? 10 : 126,
            bottom: compact ? 56 : 10,
            child: flutter.Align(
              alignment: Alignment.bottomLeft,
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 340), child: _buildReplayControls()),
            ),
          ),
        Positioned(
          right: 10,
          bottom: 10,
          child: Material(
            color: const Color(0xE6FFFFFF),
            borderRadius: BorderRadius.circular(8),
            elevation: 1,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: _replaySlot == null ? () => _zoomBy(1.5) : null,
                  icon: const Icon(Icons.add, size: 18),
                  constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                  padding: EdgeInsets.zero,
                ),
                IconButton(
                  onPressed: _replaySlot == null ? () => _zoomBy(1 / 1.5) : null,
                  icon: const Icon(Icons.remove, size: 18),
                  constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                  padding: EdgeInsets.zero,
                ),
                IconButton(
                  onPressed: _replaySlot == null ? _resetViewport : null,
                  icon: const Icon(Icons.fit_screen, size: 18),
                  constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                  padding: EdgeInsets.zero,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReplayControls() {
    final active = _replaySlot;
    final a = _replayResults[ReplaySlot.a];
    final b = _replayResults[ReplaySlot.b];
    final ready = !_loading && _buildError == null && _scene != null;
    return Material(
      color: const Color(0xF5FFFFFF),
      borderRadius: BorderRadius.circular(8),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                Text(
                  active == null ? '固定轨迹 A/B' : '正在回放 ${active.name.toUpperCase()}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                if (active == null)
                  for (final slot in ReplaySlot.values)
                    TextButton(
                      onPressed: ready ? () => _requestRebuild(replaySlot: slot) : null,
                      child: Text('运行 ${slot.name.toUpperCase()}'),
                    )
                else
                  TextButton(
                    onPressed: () => setState(() => _stopReplay(restoreLimits: true)),
                    child: const Text('停止回放'),
                  ),
              ],
            ),
            if (a != null || b != null) ...[
              const Text('布局 / 绘制 P95 · 每帧绘制指令', style: TextStyle(fontSize: 10, color: Color(0xFF475569))),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _ReplaySummary('A', a)),
                  const SizedBox(width: 6),
                  Expanded(child: _ReplaySummary('B', b)),
                ],
              ),
              if (a != null && b != null && a.workload != b.workload)
                const Text('两次的输入数据或起始视口条件不同', style: TextStyle(fontSize: 10, color: Color(0xFF92400E))),
            ],
          ],
        ),
      ),
    );
  }
}

class _ReplaySummary extends StatelessWidget {
  final String label;
  final PerformanceReplayResult? result;

  const _ReplaySummary(this.label, this.result);

  @override
  Widget build(BuildContext context) {
    final sample = result;
    const style = TextStyle(fontSize: 10, color: Color(0xFF334155));
    if (sample == null) return Text('$label · 待运行', style: style);

    String number(double? value) => value?.toStringAsFixed(1) ?? '—';
    final config = sample.config;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label · ${config.effectiveBatchColorCount} 色 · ${config.sortByColor ? '按色' : '原序'}'
          ' · ${(100 * config.fillOpacity).round()}% · ${config.outlineWidth.toStringAsFixed(1)} px',
          style: style,
        ),
        Text(
          '${number(sample.layoutP95Ms)} / ${number(sample.paintP95Ms)} ms · ${number(sample.averageDrawCalls)}',
          style: style,
        ),
        Text(
          '${(sample.elapsed.inMilliseconds / 1000).toStringAsFixed(1)} s · ${sample.paintedFrames} 帧',
          style: style,
        ),
      ],
    );
  }
}
