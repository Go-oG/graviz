import 'dart:async';

import 'package:graviz/graviz.dart';

typedef DataCommitHandler = void Function(DataCommit event);

typedef DataBindingErrorHandler = void Function(String message, Object error, StackTrace stackTrace);

final class DataProviderManager implements Disposable {
  final Map<DataProvider, UniqueList<Mark>> _providerMarkMap = {};
  final Map<DataProvider, StreamSubscription<DataCommit>> _providerSubsMap = {};
  bool _disposed = false;

  final DataCommitHandler onCommit;
  final DataBindingErrorHandler onError;

  DataProviderManager({required this.onCommit, required this.onError});

  UniqueList<Mark>? marksOf(DataBucket provider) => _providerMarkMap[provider];

  FutureOr<void> sync(List<Mark> marks) async {
    if (_disposed) return;

    final nextMap = <DataProvider, UniqueList<Mark>>{};
    for (final mark in marks) {
      nextMap.putIfAbsent(mark.dataProvider, UniqueList.new).add(mark);
    }

    final removedProviders = _providerMarkMap.keys.where((provider) => !nextMap.containsKey(provider)).toList();
    final newProviders = nextMap.keys.where((provider) => !_providerMarkMap.containsKey(provider)).toList();

    for (final provider in removedProviders) {
      await _providerSubsMap.remove(provider)?.cancel();
      _providerMarkMap.remove(provider);
      if (_disposed) return;
    }

    final subscribedProviders = <DataProvider>[];
    try {
      for (final provider in newProviders) {
        if (!_providerSubsMap.containsKey(provider)) {
          _providerSubsMap[provider] = provider.commits.listen(
            onCommit,
            onError: (Object error, StackTrace stack) {
              onError('Error in provider.commits($provider)', error, stack);
            },
          );
        }
        subscribedProviders.add(provider);
      }
      if (subscribedProviders.isNotEmpty) {
        // 数据源之间互不依赖，并行初始化，避免多个 HTTP 请求串行等待
        await Future.wait(subscribedProviders.map((provider) => Future<void>.sync(() => provider.init())));
      }
    } catch (_) {
      for (final provider in subscribedProviders) {
        await _providerSubsMap.remove(provider)?.cancel();
      }
      rethrow;
    }

    if (_disposed) {
      for (final provider in subscribedProviders) {
        await _providerSubsMap.remove(provider)?.cancel();
      }
      return;
    }

    _providerMarkMap
      ..clear()
      ..addAll(nextMap);
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final sub in _providerSubsMap.values) {
      unawaited(sub.cancel());
    }
    _providerSubsMap.clear();
    _providerMarkMap.clear();
  }
}
