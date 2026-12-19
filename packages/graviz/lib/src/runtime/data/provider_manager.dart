import 'dart:async';

import 'package:flutter/foundation.dart' show internal;
import 'package:graviz/graviz.dart';

typedef DataCommitHandler = void Function(DataCommit event);

typedef DataBindingErrorHandler = void Function(String message, Object error, StackTrace stackTrace);

final class DataProviderManager implements Disposable {
  Map<DataProvider, UniqueList<Mark>> _providerMarkMap = {};
  final Map<DataProvider, DataCommitSubscription> _providerSubsMap = {};
  bool _disposed = false;
  int _syncVersion = 0;

  final DataCommitHandler onCommit;
  final DataBindingErrorHandler onError;

  DataProviderManager({required this.onCommit, required this.onError});

  UniqueList<Mark>? marksOf(DataBucket provider) => _providerMarkMap[provider];

  /// 等待调用时已经提交的版本到达订阅，不等待仍在合并窗口内的修改。
  Future<void> waitForCommits() async {
    if (_providerSubsMap.isEmpty) return;
    // 默认合并窗口的提交在微任务中产生，先让已排队的提交更新版本。
    await Future<void>.value();
    List<Future<void>>? pending;
    for (final sub in _providerSubsMap.values) {
      final wait = sub.waitForCommits();
      if (wait != null) (pending ??= []).add(wait);
    }
    if (pending != null) await Future.wait(pending);
  }

  FutureOr<void> sync(List<Mark> marks) async {
    if (_disposed) return;

    final version = ++_syncVersion;
    final nextMap = <DataProvider, UniqueList<Mark>>{};
    for (final mark in marks) {
      nextMap.putIfAbsent(mark.dataProvider, UniqueList.new).add(mark);
    }

    // 新数据源并行初始化。全部成功后再切换订阅，失败时保留原来的绑定。
    final added = nextMap.keys.where((provider) => !_providerSubsMap.containsKey(provider)).toList();
    if (added.isNotEmpty) {
      await Future.wait(added.map((provider) => Future<void>.sync(provider.init)));
      if (_disposed || version != _syncVersion) return;
    }

    _providerSubsMap.removeWhere((provider, sub) {
      if (nextMap.containsKey(provider)) return false;
      _cancel(sub);
      return true;
    });
    for (final provider in added) {
      _providerSubsMap[provider] = DataCommitSubscription(provider, onCommit, onError);
    }
    _providerMarkMap = nextMap;
  }

  // cancel 立即停止事件投递，异步资源清理无需阻塞其他数据源。
  void _cancel(DataCommitSubscription sub) {
    unawaited(
      sub.cancel().catchError((Object error, StackTrace stack) {
        onError('Error cancelling provider subscription', error, stack);
      }),
    );
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final sub in _providerSubsMap.values) {
      _cancel(sub);
    }
    _providerSubsMap.clear();
    _providerMarkMap.clear();
  }
}

/// 异步广播流可能还积压着多次 batch
/// 仅在 flushNow 等待期间创建通知对象
@internal
final class DataCommitSubscription {
  final DataProvider _provider;
  late final StreamSubscription<DataCommit> _subscription;
  int _delivered;
  bool _closed = false;
  Completer<void>? _next;

  DataCommitSubscription(DataProvider provider, DataCommitHandler onCommit, DataBindingErrorHandler onError)
    : _provider = provider,
      _delivered = provider.lastCommitVersion {
    _subscription = provider.commits.listen(
      (event) {
        _delivered = event.version;
        _notify();
        onCommit(event);
      },
      onError: (Object error, StackTrace stack) {
        onError('Error in provider.commits($provider)', error, stack);
      },
      onDone: _close,
    );
  }

  Future<void>? waitForCommits() {
    if (_closed) return null;
    final provider = _provider;
    final target = provider.lastCommitVersion;
    final refresh = provider is TransformDataProvider ? provider.waitForRefresh() : null;
    if (refresh == null && _delivered >= target) return null;
    return _waitUntil(target, refresh);
  }

  Future<void> _waitUntil(int target, Future<void>? refresh) async {
    // 派生数据的版本在转换完成后才能确定。与事件投递共用唤醒机制，取消订阅也能结束等待。
    if (refresh != null) {
      unawaited(
        refresh.then((_) {
          target = _provider.lastCommitVersion;
          refresh = null;
          _notify();
        }),
      );
    }
    while (!_closed && (refresh != null || _delivered < target)) {
      await (_next ??= Completer<void>()).future;
    }
  }

  void _notify() {
    _next?.complete();
    _next = null;
  }

  void _close() {
    _closed = true;
    _notify();
  }

  Future<void> cancel() {
    _close();
    return _subscription.cancel();
  }
}
