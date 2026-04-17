import 'dart:ui' show Size, lerpDouble;

import 'package:flutter/scheduler.dart';
import 'package:graviz/graviz.dart';

import 'performance_config.dart';

enum ReplaySlot { a, b }

typedef ReplayPosition = ({double zoom, double x, double y});

final class PerformanceReplayResult {
  final PerformanceConfig config;
  final Size viewportSize;
  final double devicePixelRatio;
  final Duration elapsed;
  final int paintedFrames;
  final double? layoutP95Ms;
  final double? paintP95Ms;
  final double? averageDrawCalls;

  const PerformanceReplayResult({
    required this.config,
    required this.viewportSize,
    required this.devicePixelRatio,
    required this.elapsed,
    required this.paintedFrames,
    required this.layoutP95Ms,
    required this.paintP95Ms,
    required this.averageDrawCalls,
  });

  Object get workload => (
    config.spatialMarkKind,
    config.usesGrid ? config.spatialGridDims : (config.spatialPointCount, config.spatialDistribution),
    config.initialZoom,
    viewportSize,
    devicePixelRatio,
  );
}

/// 每个关键帧间以固定间距插值。一帧最多推进一步，慢设备也会执行完整轨迹。
final class PerformanceReplay {
  static const _path = <ReplayPosition>[
    (zoom: 2, x: 0.5, y: 0.5),
    (zoom: 4, x: 0.5, y: 0.5),
    (zoom: 4, x: 0.08, y: 0.18),
    (zoom: 4, x: 0.92, y: 0.82),
    (zoom: 6, x: 0.68, y: 0.30),
    (zoom: 2, x: 0.5, y: 0.5),
  ];
  static const _stepsPerLeg = 30;
  static const _stepInterval = Duration(microseconds: 33333);
  static final lastStep = (_path.length - 1) * _stepsPerLeg;

  final PerformanceConfig config;
  final CoordView coord;
  final double devicePixelRatio;
  final void Function(PerformanceReplayResult) onComplete;
  final Stopwatch _paintWatch = Stopwatch();
  final List<double> _layoutMs = [];
  final List<double> _paintMs = [];
  late final _ticker = Ticker(_tick);
  final (double, double) _maxZoom;
  final Size _viewportSize;
  Duration _nextStep = Duration.zero;
  Duration _elapsed = Duration.zero;
  int _step = 0;
  int _drawSamples = 0;
  int _drawCalls = 0;
  bool _disposed = false;

  PerformanceReplay({
    required this.config,
    required this.coord,
    required this.devicePixelRatio,
    required this.onComplete,
  }) : _maxZoom = (coord.xViewPort.maxZoom, coord.yViewPort.maxZoom),
       _viewportSize = coord.windowBox.size;

  void start() {
    coord.viewport.batch(() {
      if (_maxZoom.$1 < 6) coord.xViewPort.setMaxZoom(6);
      if (_maxZoom.$2 < 6) coord.yViewPort.setMaxZoom(6);
    });
    _ticker.start();
  }

  bool get isMeasuring => !_disposed && _step > 0;

  static ReplayPosition positionAt(int step) {
    assert(step >= 0 && step <= lastStep);
    if (step == lastStep) return _path.last;
    final leg = step ~/ _stepsPerLeg;
    final t = (step % _stepsPerLeg) / _stepsPerLeg;
    final from = _path[leg];
    final to = _path[leg + 1];
    return (zoom: lerpDouble(from.zoom, to.zoom, t)!, x: lerpDouble(from.x, to.x, t)!, y: lerpDouble(from.y, to.y, t)!);
  }

  void _tick(Duration elapsed) {
    if (elapsed < _nextStep) return;
    _elapsed = elapsed;
    final position = positionAt(_step++);
    coord.viewport.batch(() {
      _moveAxis(coord.xViewPort, position.zoom, position.x);
      _moveAxis(coord.yViewPort, position.zoom, position.y);
    });
    _nextStep += _stepInterval;
    if (_nextStep < elapsed) _nextStep = elapsed;
    if (_step <= lastStep) return;
    _ticker.stop();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (_disposed) return;
      final result = PerformanceReplayResult(
        config: config,
        viewportSize: _viewportSize,
        devicePixelRatio: devicePixelRatio,
        elapsed: _elapsed,
        paintedFrames: _paintMs.length,
        layoutP95Ms: _p95(_layoutMs),
        paintP95Ms: _p95(_paintMs),
        averageDrawCalls: _drawSamples == 0 ? null : _drawCalls / _drawSamples,
      );
      dispose(restoreLimits: true);
      onComplete(result);
    });
  }

  static void _moveAxis(Viewport axis, double zoom, double position) {
    axis.zoomAtView(zoom);
    axis.scrollTo(axis.maxScroll * position);
  }

  void recordLayout(double ms) {
    if (isMeasuring) _layoutMs.add(ms);
  }

  void beforePaint() {
    if (isMeasuring) {
      _paintWatch
        ..reset()
        ..start();
    }
  }

  void afterPaint() {
    if (!_paintWatch.isRunning) return;
    _paintWatch.stop();
    _paintMs.add(_paintWatch.elapsedMicroseconds / 1000);
  }

  void recordDraws(CanvasDrawSnapshot stats) {
    if (!isMeasuring) return;
    _drawSamples++;
    _drawCalls += stats.drawCallCount;
  }

  static double? _p95(List<double> samples) {
    if (samples.isEmpty) return null;
    samples.sort();
    return samples[(samples.length * 0.95).ceil() - 1];
  }

  void dispose({bool restoreLimits = false}) {
    if (_disposed) return;
    _disposed = true;
    _ticker.dispose();
    if (restoreLimits) {
      coord.viewport.batch(() {
        coord.xViewPort.setMaxZoom(_maxZoom.$1);
        coord.yViewPort.setMaxZoom(_maxZoom.$2);
      });
    }
  }
}
