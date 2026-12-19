import 'dart:async';

import 'package:graviz/graviz.dart';

enum DirtyReason { structural, rangePatch }

final class MarkDirtyState {
  bool fullDirty = false;
  final List<IntRange> ranges = [];
  final Set<DirtyReason> reasons = <DirtyReason>{};

  void markFull({DirtyReason? reason}) {
    if (reason != null) reasons.add(reason);
    fullDirty = true;
    ranges.clear();
  }

  void markRange(IntRange range, {DirtyReason? reason}) {
    if (reason != null) reasons.add(reason);
    if (fullDirty) return;
    ranges.add(range);
  }
}

typedef UpdateOperation = FutureOr<void> Function(Object token);

final class UpdateScheduler implements Disposable {
  final Context context;
  final bool Function() isDisposed;
  final bool Function(Object token) isActive;
  final void Function(String message, Object error, StackTrace stackTrace) onError;
  final FutureOr<void> Function(Object token) onFlush;
  final FutureOr<void> Function(Object token, int targetVersion) onFlushUntil;

  Map<Mark, MarkDirtyState> _pending = {};
  Map<Mark, MarkDirtyState> get pendingMarkDirtyMap => _pending;

  Timer? _mergeTimer;
  bool _disposed = false;
  Completer<void>? _updateCompleter;
  int _dirtyVersion = 0;
  int _flushedVersion = 0;

  UpdateScheduler({
    required this.context,
    required this.isDisposed,
    required this.isActive,
    required this.onError,
    required this.onFlush,
    required this.onFlushUntil,
  });

  bool get hasPending => pendingMarkDirtyMap.isNotEmpty;

  bool shouldFlushUntil(int? targetVersion) {
    if (pendingMarkDirtyMap.isEmpty) return false;
    return targetVersion == null || _flushedVersion < targetVersion;
  }

  Future<void> run(UpdateOperation operation) async {
    while (_updateCompleter != null) {
      await _updateCompleter!.future;
    }
    if (_disposed || isDisposed()) return;

    final token = context.captureLifecycleToken();
    if (!isActive(token)) return;

    final completer = Completer<void>();
    _updateCompleter = completer;
    try {
      await operation(token);
    } catch (e, stack) {
      onError('Error running queued data update', e, stack);
    } finally {
      if (identical(_updateCompleter, completer)) {
        _updateCompleter = null;
        completer.complete();
      }
      scheduleFlush();
    }
  }

  FutureOr<void> flushNow() async {
    if (_disposed || isDisposed()) return;
    _mergeTimer?.cancel();
    _mergeTimer = null;
    final targetVersion = _dirtyVersion;
    while (!_disposed && !isDisposed()) {
      final running = _updateCompleter;
      if (running != null) {
        await running.future;
        continue;
      }
      if (_flushedVersion >= targetVersion || pendingMarkDirtyMap.isEmpty) {
        return;
      }
      await run((token) => onFlushUntil(token, targetVersion));
    }
  }

  void scheduleFlush() {
    if (_disposed || isDisposed()) return;
    if (pendingMarkDirtyMap.isEmpty) return;
    if (_updateCompleter != null || _mergeTimer != null) return;

    _mergeTimer = Timer(const Duration(milliseconds: 16), () async {
      _mergeTimer = null;
      await run(onFlush);
    });
  }

  void markMarkDirty(Mark mark, {DirtyReason? reason, IntRange? range}) {
    if (_disposed || isDisposed()) return;
    _dirtyVersion++;
    final state = _pending.putIfAbsent(mark, MarkDirtyState.new);
    if (range == null) {
      state.markFull(reason: reason);
    } else {
      state.markRange(range, reason: reason);
    }
  }

  int beginFlushSnapshot() => _dirtyVersion;

  void markFlushed(int snapshotVersion) {
    if (_flushedVersion < snapshotVersion) {
      _flushedVersion = snapshotVersion;
    }
  }

  void clearPending() {
    pendingMarkDirtyMap.clear();
  }

  /// 交换待处理集合，刷新期间的新提交不会修改已取出的快照。
  Map<Mark, MarkDirtyState> takePending() {
    final snapshot = _pending;
    _pending = {};
    return snapshot;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _mergeTimer?.cancel();
    _mergeTimer = null;
    _updateCompleter?.complete();
    _updateCompleter = null;
    pendingMarkDirtyMap.clear();
  }
}
