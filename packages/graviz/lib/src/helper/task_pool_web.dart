import 'dart:async';
import 'dart:collection';

import 'package:d_util/d_util.dart';

import 'isolate_task.dart';

/// 浏览器没有原生 isolate，按并发上限将任务调度到当前事件循环
base class TaskPool implements Disposable {
  final int workerCount;
  final String debugName;
  final _pending = Queue<IsolateJob<dynamic, dynamic>>();
  final _running = <IsolateJob<dynamic, dynamic>>{};
  int _nextJobId = 0;
  bool _disposed = false;
  bool _started = false;

  TaskPool({this.workerCount = 1, this.debugName = 'graviz-isolate'}) : assert(workerCount > 0, 'workerCount 必须大于 0');

  bool get isDisposed => _disposed;
  bool get isStarted => _started;
  int get pendingCount => _pending.length;
  int get runningCount => _running.length;
  int get activeWorkerCount => _started ? workerCount : 0;

  FutureOr<void> warmUp() {
    _start();
  }

  void _start() {
    if (_disposed) {
      throw StateError('IsolateManager 已释放');
    }
    _started = true;
  }

  FutureOr<R> run<Q, R>(IsolateTask<Q, R> task, Q message) {
    _start();
    final job = IsolateJob<Q, R>(id: _nextJobId++, task: task, message: message);
    _pending.add(job);
    _pump();
    return job.future;
  }

  void _pump() {
    while (!_disposed && _pending.isNotEmpty && _running.length < workerCount) {
      final job = _pending.removeFirst();
      _running.add(job);
      unawaited(_execute(job));
    }
  }

  Future<void> _execute(IsolateJob<dynamic, dynamic> job) async {
    try {
      // 先让出事件循环，保证排队的任务在执行前可以被释放
      await Future<void>.delayed(Duration.zero);
      if (!_disposed) {
        job.complete(await job.task(job.message));
      }
    } catch (error, stackTrace) {
      job.completeError(IsolateTaskException(error.toString(), workerStackTrace: stackTrace.toString()), stackTrace);
    } finally {
      _running.remove(job);
      _pump();
    }
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _started = false;
    final error = StateError('IsolateManager 已释放');
    for (final job in _pending.followedBy(_running)) {
      job.completeError(error);
    }
    _pending.clear();
    _running.clear();
  }
}
