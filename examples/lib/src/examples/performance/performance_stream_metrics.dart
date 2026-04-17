import 'dart:collection';

import 'package:graviz/graviz.dart' show IntRange, Range;

typedef StreamMetrics = ({
  int appliedBatchesPerSecond,
  int appliedCellsPerSecond,
  double? paintP95Ms,
  int pendingApply,
  int pendingPaint,
  int pendingCells,
});

typedef _Submission = ({int version, IntRange range, int startMicros});
typedef _Application = ({int timeMicros, int batches, int cells});

/// 用渲染数据帧的版本确认应用与绘制。一次合并提交可以消费多个推送批次。
final class PerformanceStreamMetrics {
  static const _latencyWindow = 120;
  final _waitingForApply = Queue<_Submission>();
  final _waitingForPaint = Queue<_Submission>();
  final _recentApplications = Queue<_Application>();
  final _latencyMicros = Queue<int>();
  int _pendingCells = 0;
  double? _paintP95Ms;
  bool _latencyChanged = false;

  void submit({required int version, required int start, required int end, required int startMicros}) {
    _waitingForApply.addLast((version: version, range: IntRange(start, end), startMicros: startMicros));
    _pendingCells += end - start;
  }

  void applied(int version, int nowMicros) {
    if (_waitingForApply.isEmpty || _waitingForApply.first.version > version) return;
    final ranges = <IntRange>[];
    while (_waitingForApply.isNotEmpty && _waitingForApply.first.version <= version) {
      final applied = _waitingForApply.removeFirst();
      _waitingForPaint.addLast(applied);
      ranges.add(applied.range);
    }
    var cells = 0;
    for (final range in Range.mergeRanges(ranges)) {
      cells += range.end - range.start;
    }
    _recentApplications.addLast((timeMicros: nowMicros, batches: ranges.length, cells: cells));
  }

  void painted(int version, int nowMicros) {
    while (_waitingForPaint.isNotEmpty && _waitingForPaint.first.version <= version) {
      final painted = _waitingForPaint.removeFirst();
      _pendingCells -= painted.range.end - painted.range.start;
      _latencyMicros.addLast(nowMicros - painted.startMicros);
      if (_latencyMicros.length > _latencyWindow) _latencyMicros.removeFirst();
      _latencyChanged = true;
    }
  }

  StreamMetrics snapshot(int nowMicros) {
    final cutoff = nowMicros - Duration.microsecondsPerSecond;
    while (_recentApplications.isNotEmpty && _recentApplications.first.timeMicros <= cutoff) {
      _recentApplications.removeFirst();
    }
    var batches = 0;
    var cells = 0;
    for (final hit in _recentApplications) {
      batches += hit.batches;
      cells += hit.cells;
    }
    if (_latencyChanged) {
      final sorted = _latencyMicros.toList()..sort();
      _paintP95Ms = sorted[(sorted.length * 0.95).ceil() - 1] / 1000;
      _latencyChanged = false;
    }
    return (
      appliedBatchesPerSecond: batches,
      appliedCellsPerSecond: cells,
      paintP95Ms: _paintP95Ms,
      pendingApply: _waitingForApply.length,
      pendingPaint: _waitingForPaint.length,
      pendingCells: _pendingCells,
    );
  }
}
