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

  final Map<Mark, MarkDirtyState> pendingMarkDirtyMap = {};

  Timer? _mergeTimer;
  bool _isUpdating = false;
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
    while (!_disposed && !isDisposed() && _isUpdating) {
      final running = _updateCompleter;
      if (running == null) break;
      await running.future;
    }
    if (_disposed || isDisposed()) return;

    final token = context.captureLifecycleToken();
    if (!isActive(token)) return;

    final completer = Completer<void>();
    _updateCompleter = completer;
    _isUpdating = true;
    try {
      await operation(token);
    } catch (e, stack) {
      onError('Error running queued data update', e, stack);
    } finally {
      _isUpdating = false;
      if (identical(_updateCompleter, completer)) {
        _updateCompleter = null;
      }
      _completeCompleter(completer);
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
    if (_isUpdating || _mergeTimer != null) return;

    _mergeTimer = Timer(const Duration(milliseconds: 16), () async {
      _mergeTimer = null;
      await run(onFlush);
    });
  }

  void markMarkDirty(Mark mark, {DirtyReason? reason, IntRange? range}) {
    _dirtyVersion++;
    if (range == null) {
      pendingMarkDirtyMap.putIfAbsent(mark, MarkDirtyState.new).markFull(reason: reason);
    } else {
      pendingMarkDirtyMap.putIfAbsent(mark, MarkDirtyState.new).markRange(range, reason: reason);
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

  void _completeCompleter(Completer<void>? completer) {
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _mergeTimer?.cancel();
    _mergeTimer = null;
    _isUpdating = false;
    _completeCompleter(_updateCompleter);
    _updateCompleter = null;
    pendingMarkDirtyMap.clear();
  }
}
