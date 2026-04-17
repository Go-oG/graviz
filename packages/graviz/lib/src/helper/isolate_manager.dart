import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:isolate';

import 'package:csv/csv.dart';
import 'package:d_util/d_util.dart';

typedef IsolateTask<Q, R> = FutureOr<R> Function(Q message);

/// 可复用的 Isolate 任务管理器
///
/// 适合将大型 JSON、CSV 等 CPU 密集解析任务移到后台 isolate 中执行
final class IsolateManager implements Disposable {
  static final IsolateManager shared = IsolateManager(debugName: 'graviz-shared-isolate');

  final int workerCount;
  final String debugName;

  final Queue<_IsolateJob<dynamic, dynamic>> _pendingJobs = Queue<_IsolateJob<dynamic, dynamic>>();
  final Map<int, _IsolateJob<dynamic, dynamic>> _runningJobs = <int, _IsolateJob<dynamic, dynamic>>{};
  final Map<int, _IsolateWorker> _workers = <int, _IsolateWorker>{};

  ReceivePort? _resultPort;
  StreamSubscription<dynamic>? _resultSubscription;
  FutureOr<void>? _startFuture;

  int _nextJobId = 0;
  bool _disposed = false;

  IsolateManager({this.workerCount = 1, this.debugName = 'graviz-isolate'})
    : assert(workerCount > 0, 'workerCount 必须大于 0');

  bool get isDisposed => _disposed;

  bool get isStarted => _workers.isNotEmpty;

  int get pendingCount => _pendingJobs.length;

  int get runningCount => _runningJobs.length;

  int get activeWorkerCount => _workers.length;

  /// 提前创建 worker isolate，避免首次解析时承担启动成本
  FutureOr<void> warmUp() {
    _assertNotDisposed();
    return _ensureStarted();
  }

  /// 在后台 isolate 中执行任务
  ///
  /// task 应使用顶层函数或静态函数，message 和返回值也必须可跨 isolate 传递
  FutureOr<R> run<Q, R>(IsolateTask<Q, R> task, Q message) {
    _assertNotDisposed();

    final job = _IsolateJob<Q, R>(id: _nextJobId++, task: task, message: message);
    _pendingJobs.add(job);

    unawaited(
      Future.sync(_ensureStarted)
          .then((_) {
            _pump();
          })
          .catchError((Object error, StackTrace stackTrace) {
            if (_pendingJobs.remove(job)) {
              job.completeError(error, stackTrace);
            }
          }),
    );

    return job.future;
  }

  /// 在后台 isolate 中解析 JSON 字符串
  FutureOr<dynamic> parseJson(String source) {
    return run<String, dynamic>(_parseJsonInIsolate, source);
  }

  /// 在后台 isolate 中解析 JSON 字符串并转换为指定类型
  FutureOr<T> parseJsonAs<T>(String source) async {
    final value = await parseJson(source);
    return value as T;
  }

  /// 在后台 isolate 中解析 CSV 字符串
  FutureOr<List<List<dynamic>>> parseCsv(
    String source, {
    IsolateCsvParseOptions options = const IsolateCsvParseOptions(),
  }) {
    final request = _CsvParseRequest(source: source, options: options);
    return run<_CsvParseRequest, List<List<dynamic>>>(_parseCsvInIsolate, request);
  }

  FutureOr<void> _ensureStarted() {
    if (_disposed) {
      return Future<void>.error(StateError('IsolateManager 已释放'));
    }
    if (_workers.length == workerCount) {
      return Future<void>.value();
    }

    final currentStartFuture = _startFuture;
    if (currentStartFuture != null) {
      return currentStartFuture;
    }

    final startFuture = Future.sync(_start).whenComplete(() {
      _startFuture = null;
    });
    _startFuture = startFuture;
    return startFuture;
  }

  FutureOr<void> _start() async {
    _resultPort ??= ReceivePort('$debugName-result');
    _resultSubscription ??= _resultPort!.listen(_handleWorkerMessage);

    final futures = <FutureOr<void>>[];
    for (int i = 0; i < workerCount; i++) {
      if (_workers.containsKey(i)) {
        continue;
      }
      futures.add(_startWorker(i));
    }

    await Future.wait(futures.map((future) => Future.sync(() => future)));
  }

  FutureOr<void> _startWorker(int workerId) async {
    if (_disposed) {
      return;
    }

    final readyPort = ReceivePort('$debugName-ready-$workerId');
    final resultSendPort = _resultPort!.sendPort;
    try {
      final isolate = await Isolate.spawn<_IsolateStartMessage>(
        _isolateWorkerEntry,
        _IsolateStartMessage(workerId: workerId, readyPort: readyPort.sendPort, resultPort: resultSendPort),
        debugName: '$debugName-$workerId',
        errorsAreFatal: true,
      );
      if (_disposed) {
        isolate.kill(priority: Isolate.immediate);
        return;
      }

      isolate.addOnExitListener(resultSendPort, response: <Object>[_IsolateMessageType.workerExit, workerId]);
      isolate.addErrorListener(resultSendPort);

      final sendPort = await readyPort.first as SendPort;
      if (_disposed) {
        isolate.kill(priority: Isolate.immediate);
        return;
      }

      _workers[workerId] = _IsolateWorker(id: workerId, isolate: isolate, sendPort: sendPort);
    } finally {
      readyPort.close();
    }
  }

  void _pump() {
    if (_disposed || _pendingJobs.isEmpty) {
      return;
    }

    for (final worker in _workers.values) {
      while (_pendingJobs.isNotEmpty && worker.isIdle) {
        final job = _pendingJobs.removeFirst();
        worker.jobId = job.id;
        _runningJobs[job.id] = job;

        try {
          worker.sendPort.send(
            _IsolateTaskRequest(workerId: worker.id, jobId: job.id, task: job.task, message: job.message),
          );
        } catch (error, stackTrace) {
          worker.jobId = null;
          _runningJobs.remove(job.id);
          job.completeError(IsolateTaskException('任务或参数无法发送到 isolate: $error'), stackTrace);
        }
      }

      if (_pendingJobs.isEmpty) {
        return;
      }
    }
  }

  void _handleWorkerMessage(dynamic message) {
    if (_disposed) {
      return;
    }

    if (message is _IsolateTaskResult) {
      _completeJob(message.workerId, message.jobId, message.value);
      return;
    }

    if (message is _IsolateTaskError) {
      _completeJobWithError(
        message.workerId,
        message.jobId,
        IsolateTaskException(message.message, workerStackTrace: message.stackTrace),
        StackTrace.fromString(message.stackTrace),
      );
      return;
    }

    if (message is List && message.length == 2 && message[0] == _IsolateMessageType.workerExit && message[1] is int) {
      _handleWorkerExit(message[1] as int);
    }
  }

  void _completeJob(int workerId, int jobId, dynamic value) {
    final worker = _workers[workerId];
    if (worker?.jobId == jobId) {
      worker!.jobId = null;
    }

    final job = _runningJobs.remove(jobId);
    job?.complete(value);
    _pump();
  }

  void _completeJobWithError(int workerId, int jobId, Object error, StackTrace stackTrace) {
    final worker = _workers[workerId];
    if (worker?.jobId == jobId) {
      worker!.jobId = null;
    }

    final job = _runningJobs.remove(jobId);
    job?.completeError(error, stackTrace);
    _pump();
  }

  void _handleWorkerExit(int workerId) {
    final worker = _workers.remove(workerId);
    final jobId = worker?.jobId;
    if (jobId != null) {
      final job = _runningJobs.remove(jobId);
      job?.completeError(const IsolateTaskException('worker isolate 意外退出'));
    }

    if (!_disposed) {
      unawaited(
        Future.sync(() => _startWorker(workerId))
            .then((_) {
              _pump();
            })
            .catchError((Object error, StackTrace stackTrace) {
              if (_disposed) {
                return;
              }
              if (_workers.isEmpty) {
                _completePendingJobs(IsolateTaskException('worker isolate 重启失败: $error'), stackTrace);
              } else {
                _pump();
              }
            }),
      );
    }
  }

  void _completePendingJobs(Object error, [StackTrace? stackTrace]) {
    while (_pendingJobs.isNotEmpty) {
      final job = _pendingJobs.removeFirst();
      job.completeError(error, stackTrace);
    }
  }

  void _assertNotDisposed() {
    if (_disposed) {
      throw StateError('IsolateManager 已释放');
    }
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;

    final error = StateError('IsolateManager 已释放');
    _completePendingJobs(error);

    for (final job in _runningJobs.values) {
      job.completeError(error);
    }
    _runningJobs.clear();

    for (final worker in _workers.values) {
      worker.isolate.kill(priority: Isolate.immediate);
    }
    _workers.clear();

    unawaited(_resultSubscription?.cancel());
    _resultSubscription = null;
    _resultPort?.close();
    _resultPort = null;
  }
}

/// CSV 解析配置
final class IsolateCsvParseOptions {
  final String fieldDelimiter;
  final bool autoDetect;
  final String quoteCharacter;
  final String? escapeCharacter;
  final bool skipEmptyLines;
  final bool parseHeaders;
  final bool dynamicTyping;

  const IsolateCsvParseOptions({
    this.fieldDelimiter = ',',
    this.autoDetect = true,
    this.quoteCharacter = '"',
    this.escapeCharacter,
    this.skipEmptyLines = true,
    this.parseHeaders = false,
    this.dynamicTyping = false,
  });

  Csv toCsv() {
    return Csv(
      fieldDelimiter: fieldDelimiter,
      autoDetect: autoDetect,
      quoteCharacter: quoteCharacter,
      escapeCharacter: escapeCharacter,
      skipEmptyLines: skipEmptyLines,
      parseHeaders: parseHeaders,
      dynamicTyping: dynamicTyping,
    );
  }
}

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

final class _IsolateWorker {
  final int id;
  final Isolate isolate;
  final SendPort sendPort;

  int? jobId;

  _IsolateWorker({required this.id, required this.isolate, required this.sendPort});

  bool get isIdle => jobId == null;
}

final class _IsolateJob<Q, R> {
  final int id;
  final Function task;
  final Q message;
  final Completer<R> _completer = Completer<R>();

  _IsolateJob({required this.id, required this.task, required this.message});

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

final class _IsolateStartMessage {
  final int workerId;
  final SendPort readyPort;
  final SendPort resultPort;

  const _IsolateStartMessage({required this.workerId, required this.readyPort, required this.resultPort});
}

final class _IsolateTaskRequest {
  final int workerId;
  final int jobId;
  final Function task;
  final dynamic message;

  const _IsolateTaskRequest({required this.workerId, required this.jobId, required this.task, required this.message});
}

final class _IsolateTaskResult {
  final int workerId;
  final int jobId;
  final dynamic value;

  const _IsolateTaskResult({required this.workerId, required this.jobId, required this.value});
}

final class _IsolateTaskError {
  final int workerId;
  final int jobId;
  final String message;
  final String stackTrace;

  const _IsolateTaskError({
    required this.workerId,
    required this.jobId,
    required this.message,
    required this.stackTrace,
  });
}

abstract final class _IsolateMessageType {
  static const String workerExit = 'workerExit';
}

final class _CsvParseRequest {
  final String source;
  final IsolateCsvParseOptions options;

  const _CsvParseRequest({required this.source, required this.options});
}

FutureOr<void> _isolateWorkerEntry(_IsolateStartMessage message) async {
  final commandPort = ReceivePort('graviz-isolate-worker-${message.workerId}');
  message.readyPort.send(commandPort.sendPort);

  await for (final command in commandPort) {
    if (command is _IsolateTaskRequest) {
      await _runIsolateTask(command, message.resultPort);
    }
  }
}

FutureOr<void> _runIsolateTask(_IsolateTaskRequest request, SendPort resultPort) async {
  try {
    final value = await Function.apply(request.task, [request.message]);
    try {
      resultPort.send(_IsolateTaskResult(workerId: request.workerId, jobId: request.jobId, value: value));
    } catch (error, stackTrace) {
      resultPort.send(
        _IsolateTaskError(
          workerId: request.workerId,
          jobId: request.jobId,
          message: '任务结果无法发送回主 isolate: $error',
          stackTrace: stackTrace.toString(),
        ),
      );
    }
  } catch (error, stackTrace) {
    resultPort.send(
      _IsolateTaskError(
        workerId: request.workerId,
        jobId: request.jobId,
        message: error.toString(),
        stackTrace: stackTrace.toString(),
      ),
    );
  }
}

dynamic _parseJsonInIsolate(String source) {
  return jsonDecode(source);
}

List<List<dynamic>> _parseCsvInIsolate(_CsvParseRequest request) {
  return request.options.toCsv().decode(request.source);
}
