import 'dart:async';

typedef IsolateTask<Q, R> = FutureOr<R> Function(Q message);

/// 后台任务异常
final class IsolateTaskException implements Exception {
  final String message;
  final String? workerStackTrace;

  const IsolateTaskException(this.message, {this.workerStackTrace});

  @override
  String toString() {
    final stackTrace = workerStackTrace;
    if (stackTrace == null || stackTrace.isEmpty) {
      return 'IsolateTaskException: $message';
    }
    return 'IsolateTaskException: $message\n$stackTrace';
  }
}

final class IsolateJob<Q, R> {
  final int id;
  final Function task;
  final Q message;
  final Completer<R> _completer = Completer<R>();

  IsolateJob({required this.id, required this.task, required this.message});

  FutureOr<R> get future => _completer.future;

  void complete(dynamic value) {
    if (_completer.isCompleted) {
      return;
    }

    try {
      _completer.complete(value as R);
    } catch (error, stackTrace) {
      _completer.completeError(error, stackTrace);
    }
  }

  void completeError(Object error, [StackTrace? stackTrace]) {
    if (_completer.isCompleted) {
      return;
    }
    _completer.completeError(error, stackTrace);
  }
}
