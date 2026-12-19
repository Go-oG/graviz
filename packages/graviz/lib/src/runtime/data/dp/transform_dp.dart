import 'dart:async';

import 'package:flutter/foundation.dart' show internal;
import 'package:graviz/graviz.dart';
import 'package:graviz/src/runtime/data/provider_manager.dart';

typedef DataProviderConverter<S, D> = FutureOr<List<D>> Function(List<S> source);

class TransformDataProvider<S, D> extends DataProvider<D> {
  final DataProvider<S> source;
  final DataProviderConverter<S, D> converter;

  DataCommitSubscription? _sourceSub;
  Completer<void>? _pendingRefresh;
  int _sourceVersion = 0;

  TransformDataProvider({
    required this.source,
    required this.converter,
    super.idGetter,
    super.mergeDuration,
    super.syncEvent,
    super.initialData,
    super.transform,
  });

  @override
  void onDataChanged(DataEvent<D> event) {
    super.onDataChanged(event);
    if (event is DataSetEvent<D>) inheritEdits(source);
  }

  @override
  FutureOr<List<D>> onBuildDataTable() async {
    await source.init();
    if (isDisposed) return value;
    _sourceVersion = source.lastCommitVersion;
    return converter(source.rowSnapshot);
  }

  @override
  Future<void> onInit() async {
    await super.onInit();
    if (isDisposed) return;
    _sourceSub = DataCommitSubscription(source, (event) {
      if (event.version == source.lastCommitVersion) unawaited(_refresh(event.label));
    }, (message, error, stack) => logE('$message: $error', stack));
    // 异步转换期间源数据可能已经提交，在订阅生效后补齐最新版本。
    if (_sourceVersion != source.lastCommitVersion) await _refresh(null);
  }

  @internal
  Future<void>? waitForRefresh() {
    final pending = _sourceSub?.waitForCommits();
    if (pending == null) return _pendingRefresh?.future;
    return pending.then((_) => _pendingRefresh?.future);
  }

  Future<void> _refresh(String? label) async {
    // 并发转换共用一个完成信号。最新版本提交后，等待者无需再等已过期的请求。
    _pendingRefresh ??= Completer<void>();
    final version = source.lastCommitVersion;
    try {
      final data = await buildTransformedData();
      if (isDisposed || version != source.lastCommitVersion) return;
      setData(data, label: label);
      // 默认 DataBucket 在微任务中递增提交版本，等待者随后才能取得正确的目标版本。
      if (mergeDuration == Duration.zero) await Future<void>.value();
    } catch (e, s) {
      logE(e, s);
    } finally {
      if (version == source.lastCommitVersion) _finishRefresh();
    }
  }

  void _finishRefresh() {
    _pendingRefresh?.complete();
    _pendingRefresh = null;
  }

  @override
  void dispose() {
    unawaited(_sourceSub?.cancel());
    _sourceSub = null;
    _finishRefresh();
    super.dispose();
  }
}
